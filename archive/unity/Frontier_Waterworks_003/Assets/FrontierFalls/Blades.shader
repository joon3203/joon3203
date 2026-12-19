Shader "Frontier/Waterworks/Blades" {
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass {
 Cull Off
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V {float4 pos:SV_POSITION;half3 c:TEXCOORD0;float fog:TEXCOORD1;};
 V vert(float4 p:POSITION,float4 color:COLOR){
 V o;float3 w=TransformObjectToWorld(p.xyz);
 float a=sin(w.x*.54+w.z*.24-_Time.y*1.5);
 float b=sin(w.z*.6-_Time.y*3.1);
 w.x+=color.a*(.076*a+.035*b);
 o.c=color.rgb*color.rgb*(1.+.065*a);
 o.pos=TransformWorldToHClip(w);o.fog=ComputeFogFactor(o.pos.z);return o;}
 half4 frag(V i):SV_Target{return half4(MixFog(i.c,i.fog),1);}
 ENDHLSL
 }
 }
}
