Shader "Frontier/Highlands" {
 Properties { _MainTex ("Painted skyline", 2D)="white" {} }
 SubShader {
 Tags {"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"}
 Cull Off ZWrite Off
 Pass {
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
 struct V {float4 pos:SV_POSITION;float3 ray:TEXCOORD0;};
 V vert(float4 v:POSITION){ V o;o.pos=TransformObjectToHClip(v.xyz);o.ray=v.xyz;return o; }
 half4 frag(V i):SV_Target{
 float3 d=normalize(i.ray);
 float a=atan2(d.x,d.z);
 float u=1-abs(frac(.25+a*.38)*2-1);
 float v=.175+asin(clamp(d.y,-1.,1.))*1.27;
 half3 sky=SAMPLE_TEXTURE2D(_MainTex,sampler_MainTex,clamp(float2(u,v),.003,.997)).rgb;
 sky=lerp(sky,half3(.015,.084,.31),smoothstep(.78,1.,v));
 sky=lerp(half3(.55,.76,.9),sky,smoothstep(-.12,.12,v));
 return half4(sky,1);
 }
 ENDHLSL
 }
 }
}
