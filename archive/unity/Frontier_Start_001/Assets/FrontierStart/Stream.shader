Shader "Frontier/Stream" {
 SubShader {
 Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" }
 Pass {
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V {float4 pos:SV_POSITION;float3 world:TEXCOORD0;float fog:TEXCOORD1;};
 V vert(float4 v:POSITION){V o;o.pos=TransformObjectToHClip(v.xyz);o.world=TransformObjectToWorld(v.xyz);o.fog=ComputeFogFactor(o.pos.z);return o;}
 half4 frag(V i):SV_Target{
 float2 p=i.world.xz;
 float t=_Time.y;
 float q=sin(p.y*8+t*2+sin(p.x*1.3+p.y*.6+t))+sin(p.y*15+p.x*.84+t*3)+sin(p.y*2.6-p.x*.9+t);
 float f=pow(1-saturate(normalize(_WorldSpaceCameraPos-i.world).y),3.);
 half3 c=lerp(half3(.018,.29,.29),half3(.18,.64,.76),f+q*.045);
 c+=smoothstep(2.21,2.85,q)*half3(.82,.78,.65);
 return half4(MixFog(c,i.fog),1);
 }
 ENDHLSL
 }
 }
}
