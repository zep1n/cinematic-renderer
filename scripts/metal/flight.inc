 if(t<3.5f){
   float surge=bell(t,1.87,.233f);
   float q=SHAKE_FACTOR*(1.f-ease(2.54,3.45,t));
   float delta=q*(.036f*sin(5*t)+.016f*sin(10.1*t+2.2)+.003f*cos(39*t));
   eye+=right*(delta-.112f*surge*SHAKE_FACTOR)+Y*q*(.018f*sin(10.77*t)+.0042f*sin(29.11*t)+.017f*surge);
   roll+=q*(.72f*sin(t*7.75)+.33f*sin(t*16.32)+.09f*sin(t*35.2)+2.45f*surge);
   aim+=q*(right*.021f*sin(6.97*t+.66)+Y*.009f*cos(15.2*t));
 }else if(t<10.5f){
   // Prop wash rises as the drone drops into the turbulent air between cars.
   float wash=0.f;
   for(float at:{7.22f,7.66f,8.09f,8.58f,9.13f,9.56f})
     wash+=bell(t,at,.079)-.58f*bell(t,at+.107,.115);
   float amp=SHAKE_FACTOR*(.3f+.67f*ease(5.4,7.9,t))*(1.f-ease(10.09,10.5,t));
   eye+=amp*(right*(.053f*sin(7.14*t)+.0077f*cos(28.7*t)+.048f*wash)
        +Y*(.036f*sin(9.87*t)+.0085f*sin(27.4*t)+.023f*wash));
   roll+=amp*(1.61f*sin(8.72*t)+.41f*sin(24.28*t)+.17f*cos(49.98*t)+1.03f*wash);
   aim+=simd_length(aim-eye)*amp*(right*(.0052f*sin(19.81*t)+.008f*wash)+Y*(.007f*sin(11.63*t)+.0024f*cos(39.4*t)));
 }else if(t>13.f){
   float u=ease(13,13.24,t),x=keys(t,{{12.95,-3.02},{13.28,-3.76},{13.63,-4.11},{13.94,-3.39},{14.3,-1.98},{14.52,-1.29}});
   float lift=keys(t,{{12.98,1.644},{13.21,1.73},{13.72,.83},{14.19,.374},{14.51,.31}});
   float behind=keys(t,{{12.98,-5.28},{13.19,-4.78},{13.58,-2.95},{14.12,-.83},{14.265,-.89},{14.56,-3.63}});
   P end=rel(x+SHAKE_FACTOR*(.041f*sin(t*10.23)+.013f*cos(t*24.1)),lift+SHAKE_FACTOR*(.019f*cos(12.1*t)+.005f*sin(35.4*t)),behind);
   eye+=u*(end-eye);
   P target=rel(-.04f-.76f*ease(13.8,14.5,t),.61f-.222f*ease(13.76,14.46,t),keys(t,{{13,-.99},{13.67,.04},{13.92,.13},{14.28,-1.2},{14.53,-1.71}}));
   aim+=u*(target-aim);
   roll+=u*(keys(t,{{13,-7.},{13.46,-2.8},{13.88,4.4},{14.18,-2.5},{14.51,-17.}})+SHAKE_FACTOR*(.71f*sin(t*9.53)+.24f*cos(t*28.8))-roll);
   angle+=u*(keys(t,{{13,60.3},{13.59,70.2},{14.13,77.5},{14.49,86.}})-angle);
 }
