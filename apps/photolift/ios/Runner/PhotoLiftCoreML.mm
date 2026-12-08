// Core ML Real-ESRGAN engine (see PhotoLiftCoreML.h). Shares the tiling,
// reflect padding and stitching of the ncnn engine via photolift_tiling.h.
#import "PhotoLiftCoreML.h"

#import <CoreML/CoreML.h>

#include <atomic>
#include <cstring>

#include "photolift_tiling.h"

const int PhotoLiftCoreMLOk = 0;
const int PhotoLiftCoreMLCancelled = -100;

namespace {
void forwardCoreMLProgress(void *user, int done, int total) {
    PhotoLiftCoreMLProgress block = (__bridge PhotoLiftCoreMLProgress)user;
    if (block) block(done, total);
}
}  // namespace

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
    return photolift::tiling::tileCount(width, height, _ctx.T - 2 * overlap);
}

- (int)processRGBA:(const uint8_t *)input
             width:(int)width
            height:(int)height
          inStride:(int)inStride
            output:(uint8_t *)output
         outStride:(int)outStride
             scale:(int)scale
           overlap:(int)overlap
          progress:(PhotoLiftCoreMLProgress)progress {
    _cancel.store(false);
    if (overlap < 0 || _ctx.T - 2 * overlap < 16) return -5;
    void *user = progress ? (__bridge void *)progress : nullptr;
    const int rc = photolift::tiling::processTiled(input, width, height, 4, inStride,
                                                   output, 4, outStride,
                                                   4, scale, _ctx.T - 2 * overlap, overlap,
                                                   &inferCoreML, &_ctx, &_cancel,
                                                   progress ? forwardCoreMLProgress : nullptr, user);
    switch (rc) {
        case photolift::tiling::kDone: return 0;
        case photolift::tiling::kCancelled: return -100;
        case photolift::tiling::kBadArgs: return -5;
        default: return -10;
    }
}

- (void)cancel {
    _cancel.store(true);
}

@end
