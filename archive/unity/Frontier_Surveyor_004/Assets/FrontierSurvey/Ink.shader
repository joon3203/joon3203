Shader "Frontier/Surveyor/DyedCloth"
{
 SubShader {
 Tags {"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass {
 Cull Off
 HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile_fog
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 struct V { float4 p:SV_POSITION;float3 w:TEXCOORD0;half3 n:TEXCOORD1;half3 col:TEXCOORD2;float f:TEXCOORD3; };
 V vert(float4 v:POSITION,float3 n:NORMAL,float4 c:COLOR) {
 V o;o.w=TransformObjectToWorld(v.xyz);o.p=TransformWorldToHClip(o.w);
 o.n=TransformObjectToWorldNormal(n);o.col=c.rgb*c.rgb;o.f=ComputeFogFactor(o.p.z);return o;}
 half4 frag(V i):SV_Target {
 float3 n=normalize(i.n+float3(0,.00001,0));
 float3 eye=normalize(_WorldSpaceCameraPos-i.w);
 n*=dot(n,eye)<0.?-1.:1.;
 float3 l=normalize(float3(-.65,.78,.34));
 float a=dot(n,l);
 float3 shade=lerp(float3(.51,.59,.77),float3(1.17,1.09,.96),smoothstep(-.2,.05,a));
 shade+=.13*smoothstep(.45,.75,a);
 float rim=pow(1.-saturate(dot(n,eye)),3.)*saturate(a+.47);
 float brass=saturate((i.col.g-i.col.b)*4.)*saturate(i.col.r*2.);
 float spec=pow(saturate(dot(n,normalize(eye+l))),32.)*brass;
 half3 col=i.col*shade+float3(1.,.79,.41)*(.34*rim+.53*spec);
 return half4(MixFog(col,i.f),1);}
 ENDHLSL
 }
 }
}
