// Local FPV retake. Corrections are in the flight frame before projection;
// changing the eye actually reveals the suspension around the near wheel.
 if(t>=10.45f&&t<=13.05f) {
    const float w=ease(10.47,10.84,t)*(1.f-ease(12.55,13.05,t));
    float surge=keys(t,{{10.45,0},{10.8,-.045},{11.13,-.238},{11.52,.043},{11.685,0},{11.86,-.047},{12.09,-.185},{12.43,.34},{12.77,.17},{13.05,0}});
    float drift=keys(t,{{10.45,0},{10.73,.17},{11.04,.074},{11.28,-.074},{11.5,.042},{11.69,0},{11.87,-.084},{12.26,-.205},{12.67,.022},{13.04,0}});
    float unweight=keys(t,{{10.45,0},{10.67,.059},{10.98,-.015},{11.27,.057},{11.55,-.021},{11.69,0},{11.89,.042},{12.23,-.24},{12.45,-.31},{12.69,-.27},{13.04,0}});
    float catchup=keys(t,{{10.45,0},{10.75,-.062},{10.93,-.01},{11.15,.086},{11.39,-.025},{11.67,0},{11.85,.061},{12.21,.23},{12.5,.067},{12.79,-.014},{13.02,0}});
    // Band-limited deterministic wind with correlated axes plus the gyro response
    // to a short pressure impulse in the tyre wake. Rotations are radians.
    auto noise=[&](float frequency,unsigned salt){
       float x=t*frequency+salt*.023f;int k=int(floorf(x));
       auto at=[&](unsigned u){u+=1299709u+salt;u^=u>>16;u*=0x7feb352du;u^=u>>15;u*=0x846ca68bu;u^=u>>16;return float(u&65535u)/32768.f-1.f;};
       float a=at(k-1),b=at(k),c=at(k+1),d=at(k+2);
       float r=x-k;return SHAKE_FACTOR*(b+.5f*r*(c-a+r*(2*a-5*b+4*c-d+r*(3*(b-c)+d-a))));
    };
    float gust=bell(t,11.873,.11)+.40f*bell(t,11.03,.079)+.24f*bell(t,12.46,.15);
    float chop=1.0+1.03*gust;
    float a=noise(4.19,9),b=noise(5.2,64),r=noise(6.3,3),u=noise(13.3,17),v=noise(16.3,43),s=noise(14.6,6);
    float jab=SHAKE_FACTOR*(bell(t,11.850,.046)-.63*bell(t,11.952,.064)+.26*bell(t,12.067,.086));
    float x=.038f*a+.006f*u*chop-.05f*jab;
    float y=.020f*b+.005f*v*chop+.036f*jab;
    float z=.05f*noise(3.4,54)-.032f*jab;
    eye+=right*(drift+x)+front*(surge+z)+Y*(unweight+y);
    aim+=right*(catchup+drift*.32f+.013f*a)+Y*(.33f*unweight+.006f*b-.022f*w);
    float angle0=angle;
    angle+=w*(75.7f-angle0);
    float bank=keys(t,{{10.45,0},{10.75,2.6},{11.09,-1.65},{11.36,-3.7},{11.66,0},{11.98,-3.7},{12.26,1.6},{12.60,3.26},{12.9,-1.16},{13.05,0}});
    roll+=bank+1.34f*r+.47f*chop*s+.13f*noise(37.9,19)-2.72f*jab;
    float yaw=.008f*noise(6.47,77)+chop*(.0042f*noise(16.2,62)+.0012f*noise(39.55,100))-.013f*jab;
    float pitch=.005f*noise(7.1,58)+chop*(.0037f*noise(17.64,33)+.0012f*noise(43.76,717))+.015f*jab;
    aim+=simd_length(aim-eye)*(yaw*right+pitch*Y);
 }
