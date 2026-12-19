Shader "Frontier/Waterworks/Masonry" {
 SubShader {
 Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" }
 Pass {
 Cull Off
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V { float4 pos:SV_POSITION; float3 w:TEXCOORD0; half3 tint:TEXCOORD1;float fog:TEXCOORD2; };
 V vert(float4 p:POSITION,float4 c:COLOR){
 V o;o.pos=TransformObjectToHClip(p.xyz);o.w=TransformObjectToWorld(p.xyz);
 o.tint=c.rgb*c.rgb;o.fog=ComputeFogFactor(o.pos.z);return o;}
 half4 frag(V i):SV_Target{
 float2 q=i.w.xy+i.w.z*float2(.38,.04);
 float mottling=.038*sin(q.x*3.7+sin(q.y*4.))*sin(q.y*7.)+.022*cos(q.x*7.+q.y*15.);
 half3 c=i.tint*(.9+mottling+.17*smoothstep(13.,34.,i.w.y));
 float metal=saturate((i.tint.r-i.tint.g)*5.)*smoothstep(32.,37.,i.w.y);
 c+=half3(.46,.31,.13)*metal*pow(saturate(cos(q.x*.83+q.y*.63)),12.);
 return half4(MixFog(c,i.fog),1);}
 ENDHLSL
 }
 }
}
