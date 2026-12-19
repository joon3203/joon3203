Shader "Frontier/Waterworks/Watershed" {
 Properties { _MainTex("Shore depth",2D)="white"{} _SkyArt("Sky",2D)="white"{} }
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass {
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 TEXTURE2D(_MainTex);SAMPLER(sampler_MainTex);
 TEXTURE2D(_SkyArt);SAMPLER(sampler_SkyArt);
 struct V {float4 pos:SV_POSITION;float3 w:TEXCOORD0;float fog:TEXCOORD1;};
 V vert(float4 p:POSITION){
 V o;o.pos=TransformObjectToHClip(p.xyz);o.w=TransformObjectToWorld(p.xyz);o.fog=ComputeFogFactor(o.pos.z);return o;}
 half4 frag(V i):SV_Target{
 float2 p=i.w.xz;
 float d=SAMPLE_TEXTURE2D(_MainTex,sampler_MainTex,p/128.+.5).r;
 float t=_Time.y;
 float radius=length(p-float2(19.25,25.6));
 float q=sin(p.y*5.+t*2.+sin(p.x*1.3+p.y*.6+t))+sin(p.y*11.+p.x*.84+t*3.)+sin(p.y*2.6-p.x*.9+t);
 float3 ray=normalize(i.w-_WorldSpaceCameraPos);
 float2 uv=float2(.45+ray.x*.51,.23-ray.y*.84)+q*float2(.005,.026);
 half3 sky=SAMPLE_TEXTURE2D(_SkyArt,sampler_SkyArt,saturate(uv)).rgb;
 half3 c=lerp(half3(.14,.61,.48),half3(.018,.31,.32),smoothstep(.08,.93,d));
 c=lerp(c,sky,.16+.45*pow(saturate(1.+ray.y),3.));
 float foam=1.-smoothstep(.04,.24,d+.044*q);
 foam+=saturate(1.-radius*.19)*(.55+.34*sin(8.*radius-t*4.+q));
 c=lerp(c,half3(.93,1.,.96),saturate(foam));
 c+=.6*smoothstep(2.48,2.98,q);
 return half4(MixFog(c,i.fog),1);}
 ENDHLSL
 }
 }
}
