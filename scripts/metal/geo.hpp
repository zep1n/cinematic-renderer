#pragma once
#include <simd/simd.h>
#include <vector>
#include <array>
#include <cmath>
#include <cstdint>
#include <algorithm>
using P=simd_float3;
using U=simd_float2;
using Q=simd_float4;
constexpr float pi=3.14159265f;
using std::cos,std::sin,std::sqrt;
inline P norm(P p){return simd_length_squared(p)>1.e-16f?simd_normalize(p):P{0,1,0};}
inline P cp(P a,P b){return simd_cross(a,b);}
inline P forwardZ(float t){return {sin(t),0,cos(t)};}
inline P rightX(float t){return {cos(t),0,-sin(t)};}
inline float axisX(float z){return -25.5f*cos((std::min(427.35f,z)-231.f)*.016f);}
inline float heading(float z){return atanf(.408f*sin((std::min(427.35f,z)-231.f)*.016f));}
inline P pathAt(float z,float x=0,float h=0){return P{axisX(z),h,z}+rightX(heading(z))*x;}
struct Mat{
 uint32_t rgb; float rough,metal,glow;int kind;
 constexpr Mat(uint32_t rgb=0x808080,float rough=.4f,float metal=0,float glow=0,int kind=0):rgb(rgb),rough(rough),metal(metal),glow(glow),kind(kind){}
};
struct Node {P p,n;Q shade;U tex;uint32_t rgb;int tag;};
struct Geo {
 std::vector<Node> v;std::vector<unsigned> ids;
 unsigned put(P p,P n,Mat m,U uv={0,0}){
    v.push_back({p,norm(n),{m.rough,m.metal,m.glow,float(m.kind)},uv,m.rgb,0});return unsigned(v.size()-1);}
 void tri(int a,int b,int c){ids.push_back(a);ids.push_back(b);ids.push_back(c);}
 void quad(P a,P b,P c,P d,Mat m,U reps={1,1}){
   P n=cp(c-a,d-b);int q=put(a,n,m);put(b,n,m,{reps.x,0});put(c,n,m,reps);put(d,n,m,{0,reps.y});tri(q,q+1,q+2);tri(q+2,q+3,q);}
 void prism(P c,P u,P w,P f,Mat m){
   for(int i=0;i<3;i++){
     P ll=c-u-w,lr=c+u-w,ur=c+u+w,ul=c-u+w;
     quad(ll+f,lr+f,ur+f,ul+f,m);quad(lr-f,ll-f,ul-f,ur-f,m);
     std::swap(u,w);std::swap(w,f);
   }}
 void block(P c,P size,Mat m,float yaw=0){prism(c,rightX(yaw)*size.x*.5f,{0,size.y*.5f,0},forwardZ(yaw)*size.z*.5f,m);}
 void rod(P a,P b,float r,Mat m,int sides=12,float r2=-1){
    if(r2<0)r2=r;P D=norm(b-a),A=norm(cp(D,std::abs(D.y)>.9f?P{1,0,0}:P{0,1,0})),B=cp(D,A);
    unsigned h=put(a,-D,m),j=put(b,D,m);
    for(int i=0;i<sides;i++){
       float t=2*pi*i/sides; P u=cos(t)*A+sin(t)*B,n=u+D*((r-r2)/std::max(.0001f,simd_length(b-a)));
       int q=put(a+r*u,n,m);put(b+r2*u,n,m);put(a+r*u,-D,m);put(b+r2*u,D,m);
       int next=i+1==sides?h+2:q+4;
       tri(q,next,next+1);tri(q,next+1,q+1);tri(h,next+2,q+2);tri(j,q+3,next+3);
    }}
 void oval(P center,P radii,Mat m,int lon=24,int lat=14){
    int off=v.size();for(int i=0;i<=lat;i++)for(int j=0;j<lon;j++){
       float a=pi*(float(i)/lat-.5f),b=2*pi*j/lon;P n={cos(b)*cos(a),sin(a),sin(b)*cos(a)};
       int q=put(center+n*radii,n/radii,m);
       if(i){int k=off+lon*i+(j+1)%lon;if(i<lat)tri(q,k,k-lon);if(i>1)tri(q,k-lon,q-lon);}
    }}
};
