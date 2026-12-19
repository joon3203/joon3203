Shader "Frontier/Waterworks/Mist" {
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent+1" "RenderType"="Transparent"}
 Pass {
 Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V {float4 pos:SV_POSITION;float3 uv:TEXCOORD0;};
 V vert(float4 p:POSITION,float2 uv:TEXCOORD0){
 V o;float seed=p.x-uv.x*0.54+p.z;
 p.y+=.32*uv.y*sin(_Time.y*2.3+seed);
 o.pos=TransformObjectToHClip(p.xyz);o.uv=float3(uv,seed);return o;}
 half4 frag(V i):SV_Target{
 float2 a=i.uv.xy*2.-1.;
 float t=_Time.y*2.5;
 float n=sin(a.x*9.+i.uv.z)*sin(a.y*12.-t)+.56*sin(a.y*17.+a.x*4.-t);
 float alpha=pow(saturate(1.-dot(a,a)),1.8)*(.41+.104*n);
 return half4(.84,.98,1.,alpha);}
 ENDHLSL
 }
 }
}
