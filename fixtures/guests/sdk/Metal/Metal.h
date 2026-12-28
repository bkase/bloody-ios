// What the test apps use of Metal. Written here, from the documentation.
#pragma once
#import <Foundation/Foundation.h>
typedef struct { NSUInteger width, height, depth; } MTLSize;
typedef struct { NSUInteger x, y, z; } MTLOrigin;
typedef struct { MTLOrigin origin; MTLSize size; } MTLRegion;
typedef struct { double originX, originY, width, height, znear, zfar; } MTLViewport;
typedef struct { NSUInteger x, y, width, height; } MTLScissorRect;
typedef struct { double red, green, blue, alpha; } MTLClearColor;
@interface MTLTextureDescriptor : NSObject
+ (MTLTextureDescriptor *)texture2DDescriptorWithPixelFormat:(NSUInteger)f width:(NSUInteger)w height:(NSUInteger)h mipmapped:(BOOL)m;
@property NSUInteger usage, textureType, arrayLength;
@end
@interface MTLSamplerDescriptor : NSObject
@property NSUInteger minFilter, magFilter, sAddressMode, tAddressMode;
@end
@interface MTLDepthStencilDescriptor : NSObject
@property NSUInteger depthCompareFunction;
@property (getter=isDepthWriteEnabled) BOOL depthWriteEnabled;
@end
@interface MTLList : NSObject
- (id)objectAtIndexedSubscript:(NSUInteger)i;
@end
@interface MTLRenderPassAttachment : NSObject
@property (retain) id texture, resolveTexture;
@property NSUInteger loadAction, storeAction, slice;
@property MTLClearColor clearColor;
@property double clearDepth;
@end
@interface MTLRenderPassDescriptor : NSObject
+ (MTLRenderPassDescriptor *)renderPassDescriptor;
@property (readonly) id colorAttachments;
@property (retain) MTLRenderPassAttachment *depthAttachment;
@end
@interface MTLRenderPipelineColor : NSObject
@property NSUInteger pixelFormat, sourceRGBBlendFactor, destinationRGBBlendFactor, sourceAlphaBlendFactor, destinationAlphaBlendFactor, writeMask;
@property (getter=isBlendingEnabled) BOOL blendingEnabled;
@end
@interface MTLVertexAttribute : NSObject
@property NSUInteger format, offset, bufferIndex;
@end
@interface MTLVertexLayout : NSObject
@property NSUInteger stride, stepFunction, stepRate;
@end
@interface MTLVertexDescriptor : NSObject
+ (MTLVertexDescriptor *)vertexDescriptor;
@property (readonly) id attributes, layouts;
@end
@interface MTLRenderPipelineDescriptor : NSObject
@property (retain) id vertexFunction, fragmentFunction;
@property (retain) MTLVertexDescriptor *vertexDescriptor;
@property (readonly) id colorAttachments;
@property NSUInteger depthAttachmentPixelFormat;
@end
@interface MTLFunctionConstantValues : NSObject
- (void)setConstantValue:(const void *)v type:(NSUInteger)t atIndex:(NSUInteger)i;
@end
@protocol MTLThing <NSObject>
@property (copy) NSString *label;
- (NSString *)name;
- (id)newCommandQueue;
- (id)newLibraryWithSource:(NSString *)s options:(id)o error:(NSError **)e;
- (id)newFunctionWithName:(NSString *)n;
- (id)newFunctionWithName:(NSString *)n constantValues:(id)v error:(NSError **)e;
- (NSArray *)functionNames;
- (id)newComputePipelineStateWithFunction:(id)f error:(NSError **)e;
- (id)newRenderPipelineStateWithDescriptor:(id)d error:(NSError **)e;
- (id)newBufferWithLength:(NSUInteger)n options:(NSUInteger)o;
- (id)newBufferWithBytes:(const void *)b length:(NSUInteger)n options:(NSUInteger)o;
- (id)newTextureWithDescriptor:(id)d;
- (id)newSamplerStateWithDescriptor:(id)d;
- (id)newDepthStencilStateWithDescriptor:(id)d;
- (id)commandBuffer;
- (id)computeCommandEncoder;
- (id)blitCommandEncoder;
- (id)renderCommandEncoderWithDescriptor:(id)d;
- (void)setComputePipelineState:(id)p;
- (void)setRenderPipelineState:(id)p;
- (void)setBuffer:(id)b offset:(NSUInteger)o atIndex:(NSUInteger)i;
- (void)setBytes:(const void *)b length:(NSUInteger)n atIndex:(NSUInteger)i;
- (void)setTexture:(id)t atIndex:(NSUInteger)i;
- (void)setVertexBuffer:(id)b offset:(NSUInteger)o atIndex:(NSUInteger)i;
- (void)setVertexBytes:(const void *)b length:(NSUInteger)n atIndex:(NSUInteger)i;
- (void)setFragmentBytes:(const void *)b length:(NSUInteger)n atIndex:(NSUInteger)i;
- (void)setFragmentTexture:(id)t atIndex:(NSUInteger)i;
- (void)setFragmentSamplerState:(id)s atIndex:(NSUInteger)i;
- (void)setDepthStencilState:(id)s;
- (void)setCullMode:(NSUInteger)m;
- (void)setScissorRect:(MTLScissorRect)r;
- (void)setViewport:(MTLViewport)v;
- (void)setThreadgroupMemoryLength:(NSUInteger)n atIndex:(NSUInteger)i;
- (void)dispatchThreadgroups:(MTLSize)n threadsPerThreadgroup:(MTLSize)e;
- (void)dispatchThreads:(MTLSize)n threadsPerThreadgroup:(MTLSize)e;
- (void)drawPrimitives:(NSUInteger)t vertexStart:(NSUInteger)s vertexCount:(NSUInteger)n;
- (void)drawPrimitives:(NSUInteger)t vertexStart:(NSUInteger)s vertexCount:(NSUInteger)n instanceCount:(NSUInteger)i;
- (void)drawIndexedPrimitives:(NSUInteger)t indexCount:(NSUInteger)n indexType:(NSUInteger)w indexBuffer:(id)b indexBufferOffset:(NSUInteger)o;
- (void)copyFromBuffer:(id)b sourceOffset:(NSUInteger)o toBuffer:(id)d destinationOffset:(NSUInteger)p size:(NSUInteger)n;
- (void)copyFromBuffer:(id)b sourceOffset:(NSUInteger)o sourceBytesPerRow:(NSUInteger)r sourceBytesPerImage:(NSUInteger)i sourceSize:(MTLSize)s toTexture:(id)t destinationSlice:(NSUInteger)l destinationLevel:(NSUInteger)m destinationOrigin:(MTLOrigin)a;
- (void)copyFromTexture:(id)b sourceSlice:(NSUInteger)l sourceLevel:(NSUInteger)m sourceOrigin:(MTLOrigin)a sourceSize:(MTLSize)s toBuffer:(id)d destinationOffset:(NSUInteger)o destinationBytesPerRow:(NSUInteger)r destinationBytesPerImage:(NSUInteger)i;
- (void)fillBuffer:(id)b range:(NSRange)r value:(uint8_t)v;
- (void)endEncoding;
- (void)presentDrawable:(id)d;
- (void)addCompletedHandler:(void (^)(id))b;
- (void)commit;
- (void)waitUntilCompleted;
- (NSUInteger)status;
- (void *)contents;
- (NSUInteger)length;
- (NSUInteger)width;
- (NSUInteger)height;
- (void)replaceRegion:(MTLRegion)r mipmapLevel:(NSUInteger)l withBytes:(const void *)b bytesPerRow:(NSUInteger)n;
- (void)getBytes:(void *)b bytesPerRow:(NSUInteger)n fromRegion:(MTLRegion)r mipmapLevel:(NSUInteger)l;
- (id)texture;
@end
extern id<MTLThing> MTLCreateSystemDefaultDevice(void);
static inline MTLSize MTLSizeMake(NSUInteger w, NSUInteger h, NSUInteger d) { MTLSize s = {w, h, d}; return s; }
static inline MTLRegion MTLRegionMake2D(NSUInteger x, NSUInteger y, NSUInteger w, NSUInteger h) { MTLRegion r = {{x, y, 0}, {w, h, 1}}; return r; }
static inline MTLClearColor MTLClearColorMake(double r, double g, double b, double a) { MTLClearColor c = {r, g, b, a}; return c; }
