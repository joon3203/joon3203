shader_type spatial;
render_mode cull_disabled;
uniform int kind=0;
varying vec3 wp;
void vertex(){
 wp=VERTEX;
 if(kind==1){
 float w=sin(wp.x*.61+wp.z*.24+TIME*2.)+.45*sin(wp.x*.17-wp.z*.32+TIME*3.);
 VERTEX.x+=w*COLOR.a*.18;
 VERTEX.z+=.065*cos(TIME*3.+wp.x)*COLOR.a;
 }
}
void fragment(){
 vec3 c=COLOR.rgb;
 if(kind==2){
 float t=TIME*1.7;
 float w=sin(wp.z*6.-t+sin(wp.x*2.+t))+sin(wp.z*11.-t*1.3+wp.x*.8);
 c=mix(c,vec3(.87,1.,1.),smoothstep(1.76,2.,w)*.8);
 c+=.06*sin(wp.z*.74+wp.x*.43+t*.5);
 }
 if(kind==3){
 c+=.09*sin(wp.y*2.+TIME*9.+sin(wp.x*7.)*2.);
 }
 ALBEDO=c;
 ROUGHNESS=1.;
 if(kind==1||kind==2||kind==3)NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
}
