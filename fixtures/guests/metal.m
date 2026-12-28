// links: Metal
// Shaders from source: threads that count, textures that are written, triangles that are drawn.
#import <Metal/Metal.h>
extern int printf(const char *, ...);
static NSString *const source = @"#include <metal_stdlib>\n"
"using namespace metal;\n"
"constant int kTimes [[function_constant(0)]];\n"
"constant float kWeights[3] = { 0.25, 0.5, 0.25 };\n"
"struct Numbers { float scale; int add; float3 tint; };\n"
"static float square(float x) { return x * x; }\n"
"kernel void count(device float *out [[buffer(0)]], constant Numbers &n [[buffer(1)]], uint i [[thread_position_in_grid]], uint2 g [[threads_per_threadgroup]]) {\n"
"  float v = 0; for (int j = 0; j < int(i % 5) + 1; j++) { if (j == 3) continue; v += square(float(j)) * n.scale; }\n"
"  out[i] = v + n.add + n.tint.y;\n"
"}\n"
"kernel void sums(device const int *in [[buffer(0)]], device int *out [[buffer(1)]], threadgroup int *shared [[threadgroup(0)]], uint i [[thread_index_in_threadgroup]], uint g [[threadgroup_position_in_grid]], uint n [[threads_per_threadgroup]]) {\n"
"  shared[i] = in[g * n + i]; threadgroup_barrier(mem_flags::mem_threadgroup);\n"
"  if (i == 0) { int s = 0; for (uint j = 0; j < n; j++) s += shared[j]; out[g] = s * kTimes; }\n"
"}\n"
"kernel void adds(device atomic_int &sum [[buffer(0)]], uint i [[thread_position_in_grid]]) { atomic_fetch_add_explicit(&sum, int(i), memory_order_relaxed); }\n"
"kernel void paint(texture2d<float, access::write> t [[texture(0)]], uint2 p [[thread_position_in_grid]]) {\n"
"  float2 uv = float2(p) / float2(t.get_width(), t.get_height()); t.write(float4(uv, length(uv - 0.5) < 0.3 ? 1.0 : 0.0, 1), p);\n"
"}\n"
"struct Out { float4 position [[position]]; float2 uv; float4 color; float size [[point_size]]; };\n"
"vertex Out corner(uint i [[vertex_id]], uint n [[instance_id]], constant float4 *at [[buffer(0)]]) {\n"
"  Out o; float2 p = float2(i & 1, i >> 1); o.position = float4(p * 2 - 1, 0, 1); o.uv = float2(p.x, 1 - p.y); o.color = at[n]; o.position.xy = o.position.xy * at[n].w + float2(at[n].xy); o.size = 4; return o;\n"
"}\n"
"fragment float4 flat_(Out in [[stage_in]]) { return float4(in.color.z, 0.5, 1, 0.5); }\n"
"fragment float4 look(Out in [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]]) { return t.sample(s, in.uv); }\n"
"struct In { float3 at [[attribute(0)]]; float4 color [[attribute(1)]]; };\n"
"vertex Out given(In in [[stage_in]]) { Out o; o.position = float4(in.at.xy * in.at.z, 0.5 * in.at.z, in.at.z); o.uv = in.at.xy; o.color = in.color; o.size = 1; return o; }\n"
"fragment half4 shown(Out in [[stage_in]], bool front [[front_facing]]) { if (in.uv.x > 0.75) discard_fragment(); return half4(in.color) * (front ? 1 : 0.5); }\n";

static id<MTLThing> device, queue, library;
static void show(id<MTLThing> t, int channel) {
    unsigned char px[16 * 16 * 4];
    [t getBytes:px bytesPerRow:16 * 4 fromRegion:MTLRegionMake2D(0, 0, 16, 16) mipmapLevel:0];
    for (int y = 0; y < 16; y++) { for (int x = 0; x < 16; x++) printf("%02x", px[(y * 16 + x) * 4 + channel]); printf("\n"); }
}
static id<MTLThing> texture(NSUInteger format) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:16 height:16 mipmapped:NO];
    d.usage = 7;
    return [device newTextureWithDescriptor:d];
}
static id<MTLThing> pipeline(NSString *v, NSString *f, BOOL blends, MTLVertexDescriptor *vd) {
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [library newFunctionWithName:v];
    d.fragmentFunction = [library newFunctionWithName:f];
    d.vertexDescriptor = vd;
    MTLRenderPipelineColor *c = [d.colorAttachments objectAtIndexedSubscript:0];
    c.pixelFormat = 70;
    if (blends) { c.blendingEnabled = YES; c.sourceRGBBlendFactor = 4; c.destinationRGBBlendFactor = 5; c.sourceAlphaBlendFactor = 1; c.destinationAlphaBlendFactor = 5; }
    NSError *e = nil;
    id p = [device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) printf("no pipeline: %s\n", [[e localizedDescription] UTF8String]);
    return p;
}
static MTLRenderPassDescriptor *pass(id t) {
    MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
    MTLRenderPassAttachment *a = [p.colorAttachments objectAtIndexedSubscript:0];
    a.texture = t; a.loadAction = 2; a.clearColor = MTLClearColorMake(0, 0, 0.2, 1);
    return p;
}
static id<MTLThing> kernel(NSString *name, MTLFunctionConstantValues *v) {
    NSError *e = nil;
    id p = [device newComputePipelineStateWithFunction:v ? [library newFunctionWithName:name constantValues:v error:&e] : [library newFunctionWithName:name] error:&e];
    if (!p) printf("no kernel: %s\n", [[e localizedDescription] UTF8String]);
    return p;
}
int main() {
    @autoreleasepool {
        device = MTLCreateSystemDefaultDevice();
        queue = [device newCommandQueue];
        NSError *e = nil;
        library = [device newLibraryWithSource:source options:nil error:&e];
        printf("%s: %lu functions\n", [[device name] UTF8String], [[library functionNames] count]);
        id<MTLThing> bad = [device newLibraryWithSource:@"kernel void x(nonsense y) { }" options:nil error:&e];
        printf("bad source: %d %d\n", bad == nil, e != nil);

        id<MTLThing> b = [queue commandBuffer], c = [b computeCommandEncoder];
        id<MTLThing> out = [device newBufferWithLength:100 * 4 options:0];
        struct { float scale; int add; float pad[2]; float tint[4]; } n = {2, 7, {0, 0}, {0, 0.25, 0, 0}};
        [c setComputePipelineState:kernel(@"count", nil)];
        [c setBuffer:out offset:0 atIndex:0];
        [c setBytes:&n length:sizeof n atIndex:1];
        [c dispatchThreads:MTLSizeMake(100, 1, 1) threadsPerThreadgroup:MTLSizeMake(32, 1, 1)];
        int in[32]; for (int i = 0; i < 32; i++) in[i] = i * i;
        id<MTLThing> sums = [device newBufferWithLength:16 options:0], total = [device newBufferWithLength:4 options:0];
        MTLFunctionConstantValues *v = [MTLFunctionConstantValues new];
        int times = 3; [v setConstantValue:&times type:29 atIndex:0];
        [c setComputePipelineState:kernel(@"sums", v)];
        [c setBytes:in length:sizeof in atIndex:0];
        [c setBuffer:sums offset:0 atIndex:1];
        [c setThreadgroupMemoryLength:32 atIndex:0];
        [c dispatchThreadgroups:MTLSizeMake(4, 1, 1) threadsPerThreadgroup:MTLSizeMake(8, 1, 1)];
        [c setComputePipelineState:kernel(@"adds", nil)];
        [c setBuffer:total offset:0 atIndex:0];
        [c dispatchThreads:MTLSizeMake(1000, 1, 1) threadsPerThreadgroup:MTLSizeMake(32, 1, 1)];
        id<MTLThing> t = texture(70);
        [c setComputePipelineState:kernel(@"paint", nil)];
        [c setTexture:t atIndex:0];
        [c dispatchThreads:MTLSizeMake(16, 16, 1) threadsPerThreadgroup:MTLSizeMake(8, 8, 1)];
        [c endEncoding];
        [b addCompletedHandler:^(id q) { printf("done %lu\n", [q status]); }];
        [b commit]; [b waitUntilCompleted];
        float *f = [out contents];
        printf("count:"); for (int i = 0; i < 12; i++) printf(" %g", f[i]); printf(" … %g\n", f[99]);
        int *s = [sums contents]; printf("sums: %d %d %d %d, adds: %d\n", s[0], s[1], s[2], s[3], *(int *)[total contents]);
        printf("painted red\n"); show(t, 0);
        printf("painted blue\n"); show(t, 2);

        b = [queue commandBuffer];
        id<MTLThing> to = texture(70), r = [b renderCommandEncoderWithDescriptor:pass(to)];
        float at[8] = {-0.5, 0.25, 1, 0.5, 0.25, 0, 0, 0.5};
        [r setRenderPipelineState:pipeline(@"corner", @"flat_", YES, nil)];
        [r setVertexBytes:at length:sizeof at atIndex:0];
        [r drawPrimitives:4 vertexStart:0 vertexCount:4 instanceCount:2];
        [r endEncoding]; [b commit];
        printf("two squares, green\n"); show(to, 1);
        printf("red\n"); show(to, 0);

        b = [queue commandBuffer]; r = [b renderCommandEncoderWithDescriptor:pass(to)];
        float all[4] = {0, 0, 1, 1};
        MTLSamplerDescriptor *sd = [MTLSamplerDescriptor new]; sd.magFilter = 1; sd.minFilter = 1;
        [r setRenderPipelineState:pipeline(@"corner", @"look", NO, nil)];
        [r setVertexBytes:all length:sizeof all atIndex:0];
        [r setFragmentTexture:t atIndex:0];
        [r setFragmentSamplerState:[device newSamplerStateWithDescriptor:sd] atIndex:0];
        [r setScissorRect:(MTLScissorRect){2, 2, 12, 12}];
        [r drawPrimitives:4 vertexStart:0 vertexCount:4];
        [r endEncoding]; [b commit];
        printf("the texture, cut\n"); show(to, 0);

        struct { float at[3]; unsigned char color[4]; } corners[4] = {{{-1, -1, 1}, {255, 0, 0, 255}}, {{1, -1, 1}, {0, 255, 0, 255}}, {{-1, 1, 3}, {0, 0, 255, 255}}, {{1, 1, 3}, {255, 255, 255, 255}}};
        unsigned short order[6] = {0, 2, 1, 1, 3, 2};
        MTLVertexDescriptor *vd = [MTLVertexDescriptor vertexDescriptor];
        MTLVertexAttribute *a0 = [vd.attributes objectAtIndexedSubscript:0], *a1 = [vd.attributes objectAtIndexedSubscript:1];
        a0.format = 30; a0.bufferIndex = 5; a1.format = 9; a1.offset = 12; a1.bufferIndex = 5;
        ((MTLVertexLayout *)[vd.layouts objectAtIndexedSubscript:5]).stride = sizeof corners[0];
        id<MTLThing> z = texture(252);
        MTLRenderPassDescriptor *p = pass(to);
        p.depthAttachment.texture = z; p.depthAttachment.loadAction = 2; p.depthAttachment.clearDepth = 1;
        MTLDepthStencilDescriptor *dd = [MTLDepthStencilDescriptor new]; dd.depthCompareFunction = 1; dd.depthWriteEnabled = YES;
        b = [queue commandBuffer]; r = [b renderCommandEncoderWithDescriptor:p];
        [r setDepthStencilState:[device newDepthStencilStateWithDescriptor:dd]];
        [r setRenderPipelineState:pipeline(@"given", @"shown", NO, vd)];
        [r setVertexBuffer:[device newBufferWithBytes:corners length:sizeof corners options:0] offset:0 atIndex:5];
        [r drawIndexedPrimitives:3 indexCount:6 indexType:0 indexBuffer:[device newBufferWithBytes:order length:sizeof order options:0] indexBufferOffset:0];
        [r endEncoding]; [b commit];
        printf("bent, red\n"); show(to, 0);
        printf("bent, blue\n"); show(to, 2);

        b = [queue commandBuffer]; id<MTLThing> l = [b blitCommandEncoder];
        id<MTLThing> bytes = [device newBufferWithLength:64 options:0];
        [l fillBuffer:bytes range:NSMakeRange(8, 8) value:7];
        [l copyFromTexture:to sourceSlice:0 sourceLevel:0 sourceOrigin:(MTLOrigin){0, 0, 0} sourceSize:MTLSizeMake(2, 1, 1) toBuffer:bytes destinationOffset:32 destinationBytesPerRow:8 destinationBytesPerImage:8];
        [l copyFromBuffer:bytes sourceOffset:8 toBuffer:bytes destinationOffset:60 size:4];
        [l endEncoding]; [b commit];
        unsigned char *y = [bytes contents]; for (int i = 0; i < 64; i++) printf("%02x", y[i]); printf("\n");
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    }
    return 0;
}
