// Core ML face of the upscaling core, shared by the app and its Photos / share
// extensions. Needs only the header-only tiler (native/photolift_tiling.h),
// not ncnn, so the extensions stay small.
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^PhotoLiftCoreMLProgress)(int done, int total);

/// Error codes, same values as photolift::ErrorCode.
FOUNDATION_EXPORT const int PhotoLiftCoreMLOk;         // 0
FOUNDATION_EXPORT const int PhotoLiftCoreMLCancelled;  // -100

/// The same Real-ESRGAN network compiled for Core ML (scripts/convert_coreml.py),
/// so iOS runs it on the Neural Engine / GPU instead of the ncnn CPU path.
/// Shares the ncnn engine's tiling, padding and stitching
/// (native/photolift_tiling.h), so the two produce the same image up to
/// fp16 rounding. The model has a fixed square input of `modelTile` pixels.
@interface PhotoLiftCoreML : NSObject

/// `compiledURL` is an .mlmodelc directory (see MLModel compileModelAtURL).
- (nullable instancetype)initWithCompiledModelURL:(NSURL *)compiledURL
                                        modelTile:(int)modelTile
                                            error:(NSError **)error;

@property(nonatomic, readonly) int modelTile;

/// Tiles (un-padded edge) this engine will run for an image of this size.
- (int)tileCountForWidth:(int)width height:(int)height overlap:(int)overlap;

/// Same contract as -[PhotoLiftEngine processRGBA:...] (4x network; scale 2
/// or 4). Tile size is derived from `modelTile` and `overlap`.
- (int)processRGBA:(const uint8_t *)input
             width:(int)width
            height:(int)height
          inStride:(int)inStride
            output:(uint8_t *)output
         outStride:(int)outStride
             scale:(int)scale
           overlap:(int)overlap
          progress:(nullable PhotoLiftCoreMLProgress)progress;

- (void)cancel;

@end

NS_ASSUME_NONNULL_END
