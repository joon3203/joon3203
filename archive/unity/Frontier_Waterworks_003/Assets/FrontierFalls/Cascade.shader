Shader "Frontier/Waterworks/Cascade" {
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent-10" "RenderType"="Transparent"}
 Pass {
 Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V {float4 pos:SV_POSITION;float2 uv:TEXCOORD0;float fog:TEXCOORD1;};
 V vert(float4 p:POSITION,float2 uv:TEXCOORD0){
 V o;o.pos=TransformObjectToHClip(p.xyz);o.uv=uv;o.fog=ComputeFogFactor(o.pos.z);return o;}
 half4 frag(V i):SV_Target{
 float t=_Time.y,y=i.uv.y,x=i.uv.x;
 float v=y*31.-t*12.;
 float u=x*47.+.41*sin(v*.32+x*45.);
 float flow=.5+.24*sin(u+sin(v*.68))+.13*sin(2.7*u+v)+.12*cos(u*.5+v*.26);
 float edge=smoothstep(0.,.09,min(x,1.-x));
 float white=saturate(flow+smoothstep(.81,1.,y)*.39+.29*(1.-edge));
 half3 c=lerp(half3(.18,.65,.76),half3(1.32,1.36,1.42),white);
 return half4(MixFog(c,i.fog),smoothstep(.02,.38,edge+flow*.28)*(.58+.4*flow));}
 ENDHLSL
 }
 }
}
