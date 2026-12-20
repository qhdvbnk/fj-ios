#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <ReplayKit/ReplayKit.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreImage/CoreImage.h>

static NSString *const FJ_FRAME_TOKEN = @"zk_84905a39b60b70b5c5f4410d80e5f719";

@interface FJBroadcastHandler : RPBroadcastSampleHandler
@property (nonatomic, strong) CIContext *ciContext;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, copy) NSString *devId;
@end

@implementation FJBroadcastHandler

- (void)broadcastStartedWithSetupInfo:(NSDictionary<NSString *, NSObject *> *)setupInfo {
    self.ciContext = [CIContext contextWithOptions:nil];
    self.session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration]];
    NSString *dev = [[[UIDevice currentDevice] identifierForVendor] UUIDString];
    self.devId = dev.length > 0 ? dev : [[NSUUID UUID] UUIDString];
}

- (void)broadcastPaused {
}

- (void)broadcastResumed {
}

- (void)broadcastFinished {
    [self.session invalidateAndCancel];
    self.session = nil;
}

- (void)processSampleBuffer:(CMSampleBufferRef)sampleBuffer withType:(RPSampleBufferType)sampleBufferType {
    if (sampleBufferType != RPSampleBufferTypeVideo) {
        return;
    }
    static CFTimeInterval lastSent = 0;
    CFTimeInterval now = CFAbsoluteTimeGetCurrent();
    if (now - lastSent < 0.9) {
        return;
    }
    lastSent = now;
    CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pixelBuffer || !self.ciContext) {
        return;
    }
    CIImage *image = [CIImage imageWithCVPixelBuffer:pixelBuffer];
    if (!image) {
        return;
    }
    CGFloat maxWidth = 900.0;
    CGFloat scale = image.extent.size.width > maxWidth ? maxWidth / image.extent.size.width : 1.0;
    CIImage *scaled = scale < 1.0 ? [image imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)] : image;
    CGImageRef cg = [self.ciContext createCGImage:scaled fromRect:scaled.extent];
    if (!cg) {
        return;
    }
    UIImage *uiImage = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    NSData *jpeg = UIImageJPEGRepresentation(uiImage, 0.55);
    if (!jpeg) {
        return;
    }
    NSString *urlString = [NSString stringWithFormat:
        @"http://38.127.133.7:10089/api/ios/frame?k=%@&dev=%@", FJ_FRAME_TOKEN, self.devId];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url || !self.session) {
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST";
    request.HTTPBody = jpeg;
    request.timeoutInterval = 8;
    [request setValue:@"image/jpeg" forHTTPHeaderField:@"Content-Type"];
    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
    }] resume];
}

@end
