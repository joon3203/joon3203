Shader "Frontier/FieldNotes/Leaves"
{
 Properties { _MainTex ("Botanical atlas",2D)="white"{} }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="AlphaTest" "RenderType"="TransparentCutout"}
 Cull Off
 Pass {
 HLSLPROGRAM
 #pragma target 3.0
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
 struct A {float4 pos:POSITION;float2 uv:TEXCOORD0;float4 data:TEXCOORD1;};
 struct V {float4 pos:SV_POSITION;float2 uv:TEXCOORD0;float3 data:TEXCOORD1;float fog:TEXCOORD2;};
 V vert(A a){
   V o;
   float3 w=TransformObjectToWorld(a.pos.xyz);
   float t=_Time.y;
   float wave=.68*sin(w.x*.54+w.z*.24-t*1.5)+.32*sin(w.z*.6-t*3.1);
   w.x+=a.uv.y*a.uv.y*a.data.w*wave;
   o.pos=TransformWorldToHClip(w);
   o.fog=ComputeFogFactor(o.pos.z);
   o.uv=a.uv;
   o.data=a.data.xyz;
   return o;
 }
 half4 frag(V i):SV_Target {
   float2 uv=i.uv;
   float2 a=lerp(float2(.004,.006),float2(.996,.994),uv);
   half4 tex=SAMPLE_TEXTURE2D(_MainTex,sampler_MainTex,(i.data.xy+a)*.5);
   float edge=min(min(uv.x,1-uv.x),1-uv.y);
   clip(tex.a*smoothstep(.003,.046,edge)-.42);
   half3 c=tex.rgb*i.data.z*lerp(half3(.52,.65,.68),half3(1.09,1.04,.92),smoothstep(.03,.68,uv.y));
   return half4(MixFog(c,i.fog),1);
 }
 ENDHLSL
 }
 }
}
