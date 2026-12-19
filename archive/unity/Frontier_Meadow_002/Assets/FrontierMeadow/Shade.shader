Shader "Frontier/FieldNotes/Shade"
{
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "Queue"="Transparent-25" "RenderType"="Transparent"}
 Blend SrcAlpha OneMinusSrcAlpha
 Cull Off ZWrite Off
 Pass {
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V {float4 pos:SV_POSITION;float2 uv:TEXCOORD0;};
 V vert(float4 p:POSITION,float2 uv:TEXCOORD0){V o;o.pos=TransformObjectToHClip(p.xyz);o.uv=uv;return o;}
 half4 frag(V i):SV_Target {float2 a=i.uv*2-1;return half4(.014,.059,.075,.56*(1.-smoothstep(.0,1.,dot(a,a))));}
 ENDHLSL
 }
 }
}
