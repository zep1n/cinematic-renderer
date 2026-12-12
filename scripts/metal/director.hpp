#pragma once
#include "geo.hpp"
static float clip01(float f){return std::clamp(f,0.f,1.f);}
static float ease(float a,float b,float x){float u=clip01((x-a)/(b-a));return u*u*(3-2*u);}
static float bell(float t,float c,float span){float x=(t-c)/span;return expf(-x*x);}
struct Knot{float at,value;};
float keys(float t,std::initializer_list<Knot> knots){
 const Knot *a=knots.begin(),*b=knots.end()-1;
 if(t<=a->at)return a->value;if(t>=b->at)return b->value;
 const Knot* q=a;while(q[1].at<t)q++;
 auto slope=[](const Knot* k){return (k[1].value-k[0].value)/(k[1].at-k[0].at);};
 auto m=[&](const Knot *k){if(k==a)return slope(a);if(k==b)return slope(b-1);
   float l=slope(k-1),r=slope(k);if(l*r<=0)return 0.f;return 2.f/(1.f/l+1.f/r);};
 float dt=q[1].at-q->at,u=(t-q->at)/dt,r=1-u;
 return r*r*((1+2*u)*q->value+dt*u*m(q))+u*u*((1+2*r)*q[1].value-dt*r*m(q+1));
}
// Longitudinal tracking speed, integrated from a smooth throttle ramp.
float integral(float t,float a,float b){float x=clip01((t-a)/(b-a));return std::max(t-b,0.f)+(b-a)*x*x*x*(1-.5f*x);}
float advance(float t){
 return -315+45*t-12*integral(t,10.5,13)+20*integral(t,13.5,18)-11*integral(t,19.25,22.75)+26*integral(t,23.5,28.5)
  -.25f*ease(14.2,14.5,t)-.29f*ease(16.4,16.7,t)-.3f*ease(24.25,24.57,t)-.35f*ease(26.6,26.99,t)-.22f*ease(28.58,28.92,t);
}
float line(float t){return keys(t,{{-1,1.5},{1,.4},{3.9,-1.5},{6.2,.85},{8.4,-.63},{10.5,.35},{11.85,-.86},{13.5,1.97},{14.25,2.37},{16.6,.25},{18,-1.92},{19.7,.96},{21.7,.43},{23.9,2.86},{25.8,-1.65},{27.6,.6},{30,-.43}});}
constexpr int nCars=9,nHist=19,nSprayers=6;
struct Director{
 P eye,rx,uy,dir;
 Q focal,screen,fx;
 Q loc[nCars],susp[nCars],rpm[nCars];
 Q hist[nSprayers*nHist];
};
P where(float t,int i=0){
 if(!i)return pathAt(advance(t),line(t));
 constexpr float gaps[]={0,11.9,18.7,26.7,26.4,37,46.4,46.6,54.7};
 constexpr float stamps[]={0,9.55,9.10,8.55,8.55,8.10,7.65,7.65,7.2};
 constexpr float lanes[]={0,-2.47,2.6,-2.67,2.46,-2.2,-2.56,2.39,1.4};
 float dt=t-stamps[i],pat=.89f*dt+2.7f*i;
 float bend=.42f*sin(pat)+.42f*sin(dt*.84f+i*.6f);
 float gap=gaps[i]+1.55f*sin(.56f*dt)*sin(.81f*i)+(.55f+.15f*i)*std::max(0.f,t-22.f);
 float aside=lanes[i]+bend+ease(12,14,t)*(1-ease(21,24,t))*.72f*line(t);
 return pathAt(advance(t)-gap,aside);
}
Q pose(float t,int i=0){
 P v=where(t,i),d=where(t+.012f,i)-where(t-.012f,i);
 float yaw=!i?.046f*bell(t,12.35,.39)-.043f*bell(t,18.7,.48f)+.068f*bell(t,24.2,.36):0.f;
 return {v.x,0,v.z,atan2f(d.x,d.z)-yaw};
}
float pathLength(float t,int i){
 float sum=0,step=(t+1)/144.f;P a=where(-1,i);
 for(int k=1;k<=144;k++){P b=where(k*step-1,i);sum+=simd_length(b-a);a=b;}return sum;
}
Director shoot(float t,int w,int h,int stage,bool b){
 Director o{};
 for(int i=0;i<nCars;i++){
  Q car=pose(t,i);o.loc[i]=car;
  float speed=simd_length(where(t+.01f,i)-where(t-.01f,i))*50;
  float turn=(pose(t+.05f,i).w-pose(t-.05f,i).w)*10;
  float lateral=turn*speed;
  float dive=-.009f*bell(t,11.86,.68f)-.007f*bell(t,20.83,.89f)+.004f*ease(23,27,t);
  float vibration=.00155f*sin(car.z*1.219f)+.0011f*cos(car.z*2.45f)+.0012f*sin(t*37.6f);
  float gear=0;for(float g:{10.95f,11.62f,12.4f,14.29f,16.47f,20.73f,24.32f,26.71f,28.62f})gear+=bell(t,g+.036f,.043f);
  float steer=atanf(3.46f*turn/speed)+.0055f*sin(7.14f*t)+.035f*bell(t,12.36,.26)-.068f*bell(t,24.25,.24);
  o.susp[i]={vibration+.0016f*gear,dive+.002f*gear,std::clamp(.00195f*lateral,-.027f,.027f),steer};
  o.rpm[i]={fmodf(pathLength(t,i)/.36f,2*pi),speed,gear,lateral};
 }
 for(int i=0;i<nSprayers;i++)for(int k=0;k<nHist;k++)o.hist[i*nHist+k]=pose(t-.025f*k,i);
 Q hero=o.loc[0];P right=rightX(hero.w),front=forwardZ(hero.w),Y={0,1,0};
 auto rel=[&](float x,float y,float z){return hero.xyz+right*x+Y*y+front*z;};
 P eye,aim;float angle,roll;
 if(t<3.5f){
    // Tight chase. Parallel tracking leaves the wing clear of the split lines.
    float travel=ease(0,3.18,t);
    P start=rel(-2.75f+.68f*travel,1.23f-.34f*travel,-4.84f+.73f*travel);
    float macro=ease(2.67,3.63,t);
    eye=start+(rel(-.79,.39,-2.13)-start)*macro;
    aim=rel(-.26f-.045f*travel,.61f,-1.25f);
    aim=aim+(rel(-.80f,.395f,-1.81f)-aim)*ease(2.68,3.58,t);
    angle=57.+8*ease(2.58,3.35,t)+11*ease(3.17,3.5,t);
    roll=-1.7+3.78*travel-11.5f*ease(2.89,3.58,t);
 }else if(t<21.75f){
    // Floating point samples across a single banked dive, overtaking arc and reverse run.
    float ahead=keys(t,{{3.5,-71},{4.7,-75},{5.8,-69.7},{6.58,-62.72},{7.2,-54.7},{7.65,-46.5},{8.10,-37},{8.55,-26.54},{9.1,-18.68},{9.55,-11.9},{10.15,-6.26},{10.8,-4.4},{11.53,-3.94},{11.98,-4.12},{12.7,-5.42},{13.55,-4.65},{14.6,-3.47},{15.9,-1.13},{16.72,1.23},{17.54,3.74},{18.65,6.46},{19,6.67},{20.28,4.88},{21.03,4.13},{21.31,3.48},{21.56,2.63},{21.76,1.87}});
    float side=keys(t,{{3.5,-33},{4.74,-18.5},{5.6,-9.7},{6.56,-3.49},{7.05,-.42},{7.39,-.65},{7.65,.08},{8.08,.76},{8.54,.02},{9.06,-.57},{9.51,.58},{10.23,.02},{10.98,-.17},{11.72,-.856},{12.1,-1.32},{12.99,-3.07},{13.62,-3.66},{14.9,-4.62},{15.84,-4.45},{16.77,-4.25},{17.59,-3.16},{18.74,-1.02},{19.82,1.86},{20.89,.45},{21.43,1.237},{21.78,1.096}});
    float alt=keys(t,{{3.5,149},{4.5,93.1},{5.3,52.11},{6.1,22.8},{6.86,6.2},{7.48,1.94},{8.26,.886},{8.86,1.04},{9.6,.57},{10.69,.284},{11.41,.208},{11.86,.37},{12.5,1.22},{13.36,1.79},{14.3,.89},{15.23,.55},{16.28,1.18},{17.3,.88},{18.67,.416},{19.47,.69},{20.4,1.07},{21.16,.621},{21.8,.365}});
    float bx=keys(t,{{3.5,1.4},{6.3,.08},{8.8,-.1},{9.88,.14},{11,-.16},{11.72,-.347},{12.17,-.28},{13.1,.03},{14.1,.08},{16.7,0},{18.6,-.22},{19.63,.2},{20.36,-.19},{21.13,.4},{21.48,.794},{21.73,.87}});
    float by=keys(t,{{3.5,.25},{6,.07},{7.4,.61},{9.45,.63},{10.64,.59},{11.47,.622},{11.91,.614},{13.51,.61},{15.96,.535},{16.54,.56},{17.88,.5},{19.03,.475},{20.61,.49},{21.8,.369}});
    float bz=keys(t,{{3.5,1.6},{7.8,1.1},{9.8,-.28},{10.99,-1.64},{11.57,-1.89},{12.33,-1.42},{13.57,-.65},{14.36,-.48},{15.75,.27},{16.8,.42},{17.83,1.24},{18.92,1.53},{19.78,1.15},{20.46,1.87},{21.1,1.69},{21.74,1.76}});
    P path=pathAt(advance(t)+ahead,side,alt);
    eye=path+(rel(side,alt,ahead)-path)*ease(9.2,10.45,t);
    float look=keys(t,{{3.5,93},{4.6,82},{5.8,64},{6.7,45},{7.26,32},{8.22,23},{9.2,19},{10,7}});
    P road=pathAt(advance(t)+ahead+look,0,by);
    aim=road+(rel(bx,by,bz)-road)*ease(8.58,9.99,t);
    angle=keys(t,{{3.5,74},{5.12,86},{7.22,89},{8.5,84},{9.8,74},{10.83,65},{11.65,76},{12.57,66},{13.87,59},{14.71,63},{15.8,72},{16.87,76},{17.89,63},{18.72,54},{19.9,58},{20.92,73},{21.75,81}});
    roll=keys(t,{{3.5,57},{4.74,35},{5.88,18},{6.78,6},{7.52,-7.25},{8.02,-3.32},{8.63,4.87},{9.1,1.15},{9.52,-3.5},{10.48,2.18},{11.63,-1.3},{12.43,-8.5},{13.21,-6.62},{14.45,2.58},{15.59,4.95},{16.93,2.12},{17.99,-3.67},{18.86,-5.09},{19.71,3.1},{20.55,1.36},{21.36,-7.65},{21.75,-12.6}});
 }else{
    float b=keys(t,{{21.75,-1.19},{22.1,-1.55},{22.9,-2.66},{23.65,-4.21},{24.37,-5.46},{25.45,-2.54},{26.37,-.58},{27.45,.73},{28.14,.95},{29.19,-.25},{30,-.52}});
    float h=keys(t,{{21.75,.39},{22.28,.54},{23.24,1.63},{24.21,2.46},{24.97,1.08},{26.09,.452},{26.91,.365},{27.92,.72},{28.9,1.06},{29.7,.835},{30,.76}});
    float gap=keys(t,{{21.75,1.82},{22.14,3.48},{22.81,4.92},{23.49,4.36},{24.34,3.41},{25.19,4.22},{26.2,4.62},{26.88,7.54},{27.42,9.24},{28.6,5.72},{29.53,4.31},{30,4.12}});
    eye=rel(b,h,-gap);
    float aimX=keys(t,{{21.75,-.86},{22.25,-.56},{22.85,-.24},{23.85,.08},{24.24,.14},{24.88,-.22},{25.6,-.16},{26.38,0},{27.43,.19},{29,-.15},{30,-.08}});
    float aimH=keys(t,{{21.75,.377},{22.12,.505},{22.89,.66},{23.88,.56},{25.2,.584},{26.72,.611},{28.1,.67},{29.53,.64},{30,.62}});
    float aimZ=keys(t,{{21.75,-1.76},{22.28,-1.97},{23.45,-.38},{24.4,-.04},{25.62,-1.3},{26.56,-1.75},{27.74,-.68},{29.4,-1.81},{30,-1.93}});
    aim=rel(aimX,aimH,aimZ);
    angle=keys(t,{{21.75,85},{22.6,61},{23.46,60},{24.37,63},{25.8,59},{26.56,64},{27.4,58},{28.72,54},{29.87,62}});
    roll=keys(t,{{21.75,12.7},{22.48,2},{23.9,-6.46},{24.29,-8.6},{25.09,4.67},{26.23,1.37},{27.54,-2.1},{28.68,2.2},{29.89,-.65}});
 }
 #include "rig.inc"
 #include "flight.inc"
 o.eye=eye;
 float tilt=roll*pi/180;
 o.dir=norm(aim-o.eye);P X=norm(cp(Y,o.dir)),up=cp(o.dir,X);
 o.uy=up*cos(tilt)-X*sin(tilt);o.rx=X*cos(tilt)+up*sin(tilt);
 o.focal={1/tanf(angle*pi/360),float(w)/h,t,1};
 o.screen={0,0,float(w),float(h)};
 o.fx={float(stage),bell(t,11.86,.138f),bell(t,12.09,.32f),o.rpm[0].y};
 return o;
}
