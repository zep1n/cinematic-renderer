        // True fastener and collar geometry. Only the camera-facing metal
        // edge should catch the lamp as the car passes under it.
        Mat zinc{0x99acb2,.18f,.77f,0,41}, ti{0x555559,.21f,.83f,0,41};
        for(float s : {-1.f,1.f}){
           auto screw=[&](P p,float size){
              b.rod(p,p-P{0,0,.0016f},size*1.36f,gun,12);
              b.rod(p-P{0,0,.0016f},p-P{0,0,.0049f},size,zinc,6);
              b.rod(p-P{0,0,.005f},p-P{0,0,.0052f},size*.43f,black,6);
           };
           for(float t : {.065f,.089f,.44f,.82f,.864f,.902f,.954f}){
             P a{s*.303f,.254f,-2.036f},d{s*.43f,.711f,-2.21f};
             b.rod(between(a,d,t),between(a,d,t+.021f),.0149f,t>.85f?zinc:ti,12);
           }
           for(float t:{.02f,.32f,.868f}){
              P a{s*.069f,.365f,-1.953f},d{s*.068f,.712f,-2.156f};
              P center=between(a,d,t)-P{0,0,.066f};
              b.rod(center,center+P{0,.013f,-.007f},.0127f,ti,12);
              screw(center-P{0,0,.013f},.0051f);
           }
           for(float a:{.02f,.18f,.31f,.45f}){
              float q=a/.55f;
              screw(P{s*a,.316f-.097f*q*q*q*q,-2.316f+.067f*q*q*q*q},.0036f);
           }
           for(float x : {.137f,.21f,.347f,.47f}){
              float q=x/.56f;
              screw(P{s*x,.754f+.082f*q*q*q*q,-2.307f+.035f*q*q},.0043f);
           }
           for(float t:{.04f,.15f,.32f,.69f,.89f,.95f}){
              P a{s*.052f,.426f,-1.974f},d{s*.584f,.454f,-1.7f};
              b.rod(between(a,d,t),between(a,d,t+.015f),.0165f,ti,12);
           }
           tube(b,ti,.0035f,32,[&](float u){
              return P{s*(.534f-.391f*u),.425f+.086f*sin(pi*u)-.013f*sin(3*pi*u),-1.72f-.249f*u};
           },6);
           b.rod({s*.118f,.347f,-2.118f},{s*.522f,.408f,-1.794f},.01f,gun,8);
        }
        exhaust(zinc,.0572f,.0565f,-2.313f,-2.303f,1);
        exhaust(ti,.0565f,.0516f,-2.313f,-2.313f,1);
