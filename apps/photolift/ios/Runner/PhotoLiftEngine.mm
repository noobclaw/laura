// Objective-C++ wrapper around photolift::Engine (see PhotoLiftEngine.h).
#import "PhotoLiftEngine.h"

#include "photolift_core.h"
#include "photolift_tiling.h"

#import <CoreML/CoreML.h>

const int PhotoLiftErrOk = photolift::kOk;
const int PhotoLiftErrCancelled = photolift::kErrCancelled;

namespace {
void forwardProgress(void *user, int done, int total) {
    PhotoLiftProgress block = (__bridge PhotoLiftProgress)user;
    if (block) block(done, total);
}
}  // namespace

@implementation PhotoLiftEngine {
    photolift::Engine *_engine;
}

- (instancetype)init {
    if ((self = [super init])) {
        _engine = new photolift::Engine();
    }
    return self;
}

- (void)dealloc {
    delete _engine;
    _engine = nullptr;
}

- (BOOL)loadParam:(NSString *)paramPath bin:(NSString *)binPath preferGpu:(BOOL)preferGpu {
    const int rc = _engine->loadFromFiles(paramPath.fileSystemRepresentation,
                                          binPath.fileSystemRepresentation,
                                          preferGpu == YES, 4);
    if (rc != photolift::kOk) {
        NSLog(@"PhotoLift: model load failed: %s", photolift::Engine::errorString(rc));
        return NO;
    }
    return YES;
}

- (BOOL)loaded {
    return _engine->loaded();
}

- (BOOL)gpuActive {
    return _engine->gpuActive();
}

- (int)tileCountForWidth:(int)width height:(int)height tile:(int)tile {
    return photolift::tileCount(width, height, tile);
}

- (int)processRGBA:(const uint8_t *)input
             width:(int)width
            height:(int)height
          inStride:(int)inStride
            output:(uint8_t *)output
         outStride:(int)outStride
             scale:(int)scale
              tile:(int)tile
           overlap:(int)overlap
          progress:(PhotoLiftProgress)progress {
    _engine->cancelFlag.store(false);
    void *user = progress ? (__bridge void *)progress : nullptr;
    return _engine->process(input, width, height, 4, inStride,
                            output, 4, outStride,
                            scale, tile, overlap,
                            progress ? forwardProgress : nullptr, user);
}

- (void)cancel {
    _engine->cancelFlag.store(true);
}

+ (NSString *)describeError:(int)code {
    return [NSString stringWithUTF8String:photolift::Engine::errorString(code)];
}

@end


// MARK: - Core ML

namespace {

struct CoreMLContext {
    __strong MLModel *model;
    __strong MLMultiArray *input;
    int T;
};

/// One padded tile through the Core ML model. `in` is CHW float RGB in
/// [0,1] of w x h (w, h <= T). The model's fixed T x T input is filled by
/// reflecting the tile itself (the same reflect-101 the tiler uses at the
/// image border), and only the w*4 x h*4 corner of the output is kept.
int inferCoreML(void *user, const float *in, int w, int h, float *out) {
    CoreMLContext *ctx = static_cast<CoreMLContext *>(user);
    const int T = ctx->T;
    if (w <= 0 || h <= 0 || w > T || h > T) return 1;
    float *dst = static_cast<float *>(ctx->input.dataPointer);
    for (int c = 0; c < 3; c++) {
        const float *plane = in + (size_t)c * w * h;
        for (int y = 0; y < T; y++) {
            const int sy = photolift::tiling::reflectIndex(y, h);
            const float *row = plane + (size_t)sy * w;
            float *d = dst + ((size_t)c * T + y) * T;
            if (w == T) {
                std::memcpy(d, row, sizeof(float) * (size_t)T);
            } else {
                for (int x = 0; x < T; x++) d[x] = row[photolift::tiling::reflectIndex(x, w)];
            }
        }
    }
    @autoreleasepool {
        NSError *err = nil;
        MLDictionaryFeatureProvider *fp =
            [[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"input" : ctx->input} error:&err];
        if (!fp) return 1;
        id<MLFeatureProvider> result = [ctx->model predictionFromFeatures:fp error:&err];
        if (!result) {
            NSLog(@"PhotoLift Core ML: prediction failed: %@", err);
            return 1;
        }
        MLMultiArray *o = [result featureValueForName:@"output"].multiArrayValue;
        if (!o || o.shape.count != 4 || o.dataType != MLMultiArrayDataTypeFloat32) return 1;
        const int M = 4;
        const long OT = o.shape[3].longValue;
        if (OT < (long)w * M || o.shape[2].longValue < (long)h * M) return 1;
        const long s1 = o.strides[1].longValue, s2 = o.strides[2].longValue, s3 = o.strides[3].longValue;
        const float *p = static_cast<const float *>(o.dataPointer);
        const int ow = w * M, oh = h * M;
        for (int c = 0; c < 3; c++) {
            float *dplane = out + (size_t)c * ow * oh;
            for (int y = 0; y < oh; y++) {
                const float *srow = p + c * s1 + (long)y * s2;
                float *drow = dplane + (size_t)y * ow;
                if (s3 == 1) {
                    std::memcpy(drow, srow, sizeof(float) * (size_t)ow);
                } else {
                    for (int x = 0; x < ow; x++) drow[x] = srow[(long)x * s3];
                }
            }
        }
    }
    return 0;
}

}  // namespace

@implementation PhotoLiftCoreML {
    CoreMLContext _ctx;
    std::atomic<bool> _cancel;
}

- (nullable instancetype)initWithCompiledModelURL:(NSURL *)compiledURL
                                        modelTile:(int)modelTile
                                            error:(NSError **)error {
    if ((self = [super init])) {
        MLModelConfiguration *config = [[MLModelConfiguration alloc] init];
        config.computeUnits = MLComputeUnitsAll;
        MLModel *model = [MLModel modelWithContentsOfURL:compiledURL configuration:config error:error];
        if (!model) return nil;
        MLMultiArray *input = [[MLMultiArray alloc] initWithShape:@[ @1, @3, @(modelTile), @(modelTile) ]
                                                         dataType:MLMultiArrayDataTypeFloat32
                                                            error:error];
        if (!input) return nil;
        _ctx.model = model;
        _ctx.input = input;
        _ctx.T = modelTile;
        _cancel.store(false);
    }
    return self;
}

- (int)modelTile {
    return _ctx.T;
}

- (int)tileCountForWidth:(int)width height:(int)height overlap:(int)overlap {
    return photolift::tileCount(width, height, _ctx.T - 2 * overlap);
}

- (int)processRGBA:(const uint8_t *)input
             width:(int)width
            height:(int)height
          inStride:(int)inStride
            output:(uint8_t *)output
         outStride:(int)outStride
             scale:(int)scale
           overlap:(int)overlap
          progress:(PhotoLiftProgress)progress {
    _cancel.store(false);
    if (overlap < 0 || _ctx.T - 2 * overlap < 16) return photolift::kErrBadArgs;
    void *user = progress ? (__bridge void *)progress : nullptr;
    const int rc = photolift::tiling::processTiled(input, width, height, 4, inStride,
                                                   output, 4, outStride,
                                                   4, scale, _ctx.T - 2 * overlap, overlap,
                                                   &inferCoreML, &_ctx, &_cancel,
                                                   progress ? forwardProgress : nullptr, user);
    switch (rc) {
        case photolift::tiling::kDone: return photolift::kOk;
        case photolift::tiling::kCancelled: return photolift::kErrCancelled;
        case photolift::tiling::kBadArgs: return photolift::kErrBadArgs;
        default: return photolift::kErrExtract;
    }
}

- (void)cancel {
    _cancel.store(true);
}

@end
