#import <Metal/Metal.h>
#import <Foundation/Foundation.h>
#include "settings.h"
#define pi zepPi
#include "director.hpp"
#include "wetset.hpp"
#include "city.hpp"
#include "captions.hpp"
#include "formula.hpp"
#include "wordmark.hpp"

#include <fstream>
#include <chrono>
#include <random>
#include <string>
using Texture=id<MTLTexture>;
using Cmd=id<MTLCommandBuffer>;
using Draw=id<MTLRenderCommandEncoder>;
using Shader=id<MTLRenderPipelineState>;
using Kernel=id<MTLComputePipelineState>;
using Watch=std::chrono::steady_clock;
struct Object {id<MTLBuffer> nodes,faces;size_t count;};
struct Film {
 id<MTLDevice> gpu;
 id<MTLLibrary> code;
 id<MTLCommandQueue> queue;
 id<MTLDepthStencilState> writeDepth,testDepth;
 int width,height,stage,samples;
 bool version;
 Texture plates,detail,mask,noise,rgba,mirror,color,z0,z1,composite,soft[6];
 Shader cloudsPack,normal,track,sky,water;
 Kernel add,shrink,develop;
 Object extra,grid,model,world,floor;
 Object copy(Geo& src,const char* name){
   fprintf(stderr,"%s  %lu faces\n",name,src.ids.size()/3);
   id<MTLBuffer> a=[gpu newBufferWithBytes:src.v.data() length:sizeof(Node)*src.v.size() options:MTLResourceStorageModeShared];
   id<MTLBuffer> b=[gpu newBufferWithBytes:src.ids.data() length:sizeof(unsigned)*src.ids.size() options:MTLResourceStorageModeShared];
   size_t n=src.ids.size();src=Geo{};return {a,b,n};
 }
 Texture img(int w,int h,MTLPixelFormat fmt=MTLPixelFormatRGBA16Float,bool host=false,bool mip=false){
   auto spec=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:w height:h mipmapped:mip];
   spec.storageMode=host?MTLStorageModeShared:MTLStorageModePrivate;
   spec.usage=fmt==MTLPixelFormatDepth32Float?MTLTextureUsage(MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead):MTLTextureUsage(MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite|MTLTextureUsageRenderTarget);
   Texture out=[gpu newTextureWithDescriptor:spec];
   if(!out){fprintf(stderr,"Metal texture unavailable (%d x %d)\n", w,h);exit(3);}
   return out;
 }
 Shader pipe(NSString* v,NSString* f,bool transparent=false){
   auto fmt=[MTLRenderPipelineDescriptor new];
   fmt.vertexFunction=[code newFunctionWithName:v];fmt.fragmentFunction=[code newFunctionWithName:f];
   auto rgb=fmt.colorAttachments[0];rgb.pixelFormat=MTLPixelFormatRGBA16Float;
   if(transparent){rgb.blendingEnabled=YES;rgb.sourceRGBBlendFactor=MTLBlendFactorSourceAlpha;rgb.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;}
   fmt.depthAttachmentPixelFormat=MTLPixelFormatDepth32Float;
   NSError *err=nil;Shader s=[gpu newRenderPipelineStateWithDescriptor:fmt error:&err];if(!s){NSLog(@"%@",err);exit(3);}return s;
 }
 Kernel op(NSString* name){
   NSError* err=nil;Kernel result=[gpu newComputePipelineStateWithFunction:[code newFunctionWithName:name] error:&err];if(!result){NSLog(@"%@",err);exit(3);}return result;
 }
 Film(int w,int N,int s,bool B,NSString *brand):width(w),height(w*9/16),stage(s),samples(N),version(B){
    int h=height;gpu=MTLCreateSystemDefaultDevice();if(!gpu){fprintf(stderr,"Metal device unavailable\n");exit(1);}
    NSLog(@"GPU %@",gpu.name);
    queue=[gpu newCommandQueue];NSError* err=nil;
    NSString *src=[NSString stringWithContentsOfFile:@"frame.metal" encoding:NSUTF8StringEncoding error:&err];
    if(!src){NSLog(@"%@",err);exit(2);}
    for(NSString* name in @[@"city",@"set",@"car",@"asphalt",@"spray",@"pack",@"pre",@"glass"]){
       NSString* blob=[NSString stringWithContentsOfFile:[name stringByAppendingString:@".metal"] encoding:NSUTF8StringEncoding error:&err];
       if(!blob){NSLog(@"%@",err);exit(3);}
       src=[src stringByReplacingOccurrencesOfString:[@"//LINK_" stringByAppendingString:name] withString:blob];
    }
    NSString *config=[NSString stringWithContentsOfFile:@"settings.h" encoding:NSUTF8StringEncoding error:&err];
    if(!config){NSLog(@"%@",err);exit(3);}
    src=[config stringByAppendingString:src];
    code=[gpu newLibraryWithSource:src options:nil error:&err];if(!code){NSLog(@"%@",err);exit(2);}
    cloudsPack=pipe(@"pack",@"spindrift",true);sky=pipe(@"skydome",@"clouds");normal=pipe(@"geometry",@"material");track=pipe(@"geometry",@"tarmac");water=pipe(@"droplet",@"spindrift",true);
    add=op(@"take");shrink=op(@"smear");develop=op(@"grade");
    auto ds=[MTLDepthStencilDescriptor new];ds.depthCompareFunction=MTLCompareFunctionLessEqual;
    ds.depthWriteEnabled=YES;writeDepth=[gpu newDepthStencilStateWithDescriptor:ds];ds.depthWriteEnabled=NO;testDepth=[gpu newDepthStencilStateWithDescriptor:ds];
    plates=img(w,h);rgba=img(w,h,MTLPixelFormatRGBA8Unorm,true);color=img(w,h);composite=img(w,h);mirror=img(w/2,h/2);
    z0=img(w,h,MTLPixelFormatDepth32Float);z1=img(w/2,h/2,MTLPixelFormatDepth32Float);
    for(int i=0;i<6;i++)soft[i]=img(w>>(i+1),h>>(i+1));
    mask=img(2048,440,MTLPixelFormatR8Unorm,true,true);
    auto bytes=wordmark(brand);
    [mask replaceRegion:MTLRegionMake2D(0,0,2048,440) mipmapLevel:0 withBytes:bytes.data() bytesPerRow:2048];
    #if USE_STUDY
    detail=img(1672,941,MTLPixelFormatRGBA8Unorm,true,true);
    std::ifstream dr("../work/rain.bin",std::ios::binary);bytes.resize(1672*941*4);
    if(!dr.read((char*)bytes.data(),bytes.size())){fprintf(stderr,"missing surface atlas");exit(3);}
    [detail replaceRegion:MTLRegionMake2D(0,0,1672,941) mipmapLevel:0 withBytes:bytes.data() bytesPerRow:1672*4];
    #else
    detail=img(1,1,MTLPixelFormatRGBA8Unorm,true);
    [detail replaceRegion:MTLRegionMake2D(0,0,1,1) mipmapLevel:0 withBytes:bytes.data() bytesPerRow:4];
    #endif
    noise=img(1024,1024,MTLPixelFormatRGBA8Unorm,true,true);bytes.resize(4*1024*1024);
    std::mt19937 gen(172);for(auto& c:bytes)c=gen()&255;
    [noise replaceRegion:MTLRegionMake2D(0,0,1024,1024) mipmapLevel:0 withBytes:bytes.data() bytesPerRow:4096];
    Cmd prep=[queue commandBuffer];auto enc=[prep blitCommandEncoder];if(USE_STUDY)[enc generateMipmapsForTexture:detail];[enc generateMipmapsForTexture:mask];[enc generateMipmapsForTexture:noise];[enc endEncoding];[prep commit];
    Geo shape,wheels[4];formula(shape,wheels);
    for(int i=0;i<4;i++){
      unsigned offset=shape.v.size();for(auto p:wheels[i].v){p.tag=i+1;shape.v.push_back(p);}
      for(auto a:wheels[i].ids)shape.ids.push_back(a+offset);
    }
    model=copy(shape,"formula");
    Geo paving;wetset(shape,paving);floor=copy(paving,"surface");grid=copy(shape,"track");lowerBlocks(shape,paving);city(shape);world=copy(shape,"district"); extra=copy(paving,"road");

 }
 void submit(Draw d,const Object &obj,int vehicle=-1){
   [d setVertexBuffer:obj.nodes offset:0 atIndex:1];
   [d setVertexBytes:&vehicle length:4 atIndex:2];
   [d drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:obj.count indexType:MTLIndexTypeUInt32 indexBuffer:obj.faces indexBufferOffset:0];
 }
 void render(Cmd list,Director& g,bool reflection){
   auto pass=[MTLRenderPassDescriptor renderPassDescriptor];
   auto c=pass.colorAttachments[0];c.texture=reflection?mirror:color;c.loadAction=MTLLoadActionClear;c.storeAction=MTLStoreActionStore;c.clearColor=MTLClearColorMake(.02,.04,.07,1);
   auto z=pass.depthAttachment;z.texture=reflection?z1:z0;z.clearDepth=1;z.loadAction=MTLLoadActionClear;z.storeAction=reflection?MTLStoreActionDontCare:MTLStoreActionStore;
   Draw d=[list renderCommandEncoderWithDescriptor:pass];g.focal.w=reflection?-1:1;
   [d setVertexBytes:&g length:sizeof(g) atIndex:0];[d setFragmentBytes:&g length:sizeof(g) atIndex:0];
   [d setFragmentTexture:mask atIndex:0];[d setFragmentTexture:noise atIndex:1];[d setFragmentTexture:detail atIndex:3];[d setDepthStencilState:writeDepth];
   [d setRenderPipelineState:sky];[d drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
   [d setRenderPipelineState:normal];
   submit(d,model,0);
   bool packVisible=g.focal.z>=3.5f&&g.focal.z<9.97f;
   if(packVisible)for(int i=1;i<nCars;i++)if(simd_dot(g.loc[i].xyz-g.eye,g.dir)>-3.1f)submit(d,model,i);
   if(!reflection){
      [d setFragmentTexture:mirror atIndex:2];[d setRenderPipelineState:track];submit(d,floor);if(g.eye.z<141.f)submit(d,extra);
      [d setRenderPipelineState:normal];}
   submit(d,grid);if(g.eye.z<141.f)submit(d,world);
   if(!reflection&&g.fx.x==3){[d setDepthStencilState:testDepth];
     if(packVisible){[d setRenderPipelineState:cloudsPack];[d drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3 instanceCount:163840];}
     if(g.eye.y<14.f){[d setRenderPipelineState:water];[d drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3 instanceCount:250036];}}
   [d endEncoding];
 }
 void filter(Cmd list,Kernel kernel,Q args,std::initializer_list<Texture> textures){
   auto e=[list computeCommandEncoder];[e setComputePipelineState:kernel];unsigned j=0;Texture last=nil;
   for(Texture a:textures){[e setTexture:a atIndex:j++];last=a;}
   [e setBytes:&args length:sizeof(Q) atIndex:0];
   [e dispatchThreads:MTLSizeMake(last.width,last.height,1) threadsPerThreadgroup:MTLSizeMake(16,16,1)];[e endEncoding];
 }
 void renderFrame(int n,std::vector<uint8_t>& pixels) {
   float t=(n+.5f)/24.f;
   Cmd cmd=[queue commandBuffer];
   if(SHOW_INTRO&&t<2.77f){
     int M=std::clamp(samples/3,2,11);
     for(int l=0;l<M;l++){
       float phase=(l+.5f)/M-.5f;
       Director g=shoot(t+.061f*phase/24,width,height,0,version);
       g.screen.x=(fmodf((l+.5f)*.618033f,1.f)-.5f)*2/width;
       g.screen.y=phase*2/height;
       render(cmd,g,false);filter(cmd,add,{1.f/M,float(l),0,0},{color,plates});
     }
   }
   int count=SHOW_SLATE&&t>14.51f?1:samples;
   for(int k=0;k<count;k++){
     float strat=(fmodf(17.71f*k+.3473f*k*k+1.71f*(n%19),1.)-.5f)*.78f;
     float phase=(k+.5f+(count>3?strat:0))/count-.5f;
     float exposure=stage==3?(.244f-.098f*bell(t,11.72,.243)+.040f*bell(t,12.34,.49)):(stage==0?.3f:.075f);
     if(t<10.5f)exposure+=.147f*ease(3.51,4,t)*(1.f-ease(9.6,10.44,t));
     if(t<3.5f)exposure+=.194f*ease(2.78,3.4,t);
     if(t>13.f)exposure+=.121f*ease(13.4,14.52,t);
     Director g=shoot(t+exposure*phase/24.f,width,height,stage,version);
     float jitter=(k+.5f)*.618033989f+float(n%17)*.3564f;
     g.screen.x=count==1?0:(jitter-floorf(jitter)-.5f)*2/width;
     g.screen.y=phase*2/height;
     if(stage>=2&&stage<=3)render(cmd,g,true);
     render(cmd,g,false);
     filter(cmd,add,{1.f/count,float(k),0,0},{color,composite});
   }
   for(int k=0;k<6;k++)filter(cmd,shrink,{float(k),t,0,0},{k==0?composite:soft[k-1],soft[k]});
   filter(cmd,develop,{float(stage),t,simd_length(shoot(t,width,height,3,true).eye-pose(t).xyz)-1.94f,0},{composite,soft[0],soft[1],soft[2],soft[3],soft[4],soft[5],z0,plates,mask,rgba});
   [cmd commit];[cmd waitUntilCompleted];if(cmd.error){NSLog(@"%@",cmd.error);exit(5);}
   [rgba getBytes:pixels.data() bytesPerRow:4*width fromRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0];
 }
};
int main(int argc,char** argv){
 @autoreleasepool{
   if(argc!=6){fprintf(stderr,"film width samples first last brand\n");return 2;}
   int w=atoi(argv[1]),N=atoi(argv[2]),first=atoi(argv[3]),last=atoi(argv[4]);
   if(w<320||w>3840||w%32!=0||N<1||N>64||first<0||last>=360||first>last)return 2;
   Film engine(w,N,3,true,[NSString stringWithUTF8String:argv[5]]);
   auto start=Watch::now();std::vector<uint8_t> pix(w*engine.height*4);
   for(int f=first;f<=last;f++)@autoreleasepool{
      engine.renderFrame(f,pix);
      if(SHOW_INTRO&&f<48)caption(pix,w,(f+.5f)/24.f);
      if(fwrite(pix.data(),1,pix.size(),stdout)!=pix.size())return 1;
      if((f-first)%12==0||f==last)fprintf(stderr,"f %03d / %03d %.2f s\n",f,last,std::chrono::duration<double>(Watch::now()-start).count());
   }
 }
}
