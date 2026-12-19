Shader "Hidden/Deokamri/Film"
{
    Properties
    {
        _MainTex ("Rendered color", 2D) = "white" {}
        _Intensity ("Strength", Range(0,1)) = 0.58
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            float _Intensity;
            float4 _MainTex_TexelSize;
            fixed4 frag(v2f_img i) : SV_Target
            {
                float2 uv = i.uv;
                float3 c = tex2D(_MainTex,uv).rgb;
                // subtle painterly warm shadows / cool deep midtones and near-neutral highlights
                float lum = dot(c, float3(0.2126,0.7152,0.0722));
                c = lerp(c, c * float3(1.06,0.987,0.912),saturate(1.0-lum)*.25*_Intensity);
                c = (c-.5)*1.06+.5;
                c = saturate(c);
                // filmic roll-off of sunlit plaster / straw
                c = c /(c+0.15) * .96;
                float2 p=uv*2-1;
                float vig=pow(saturate(1-dot(p*p,float2(.16,.22))),1.3);
                c *= lerp(1.0,vig,_Intensity*.72);
                // fine grain; no unstable high-frequency animated dither
                float grain=frac(sin(dot(uv*float2(1321.8,1710.8),float2(12.9898,78.233)))*43758.5453);
                c += (grain-.5)*.012*_Intensity;
                return fixed4(c,1);
            }
            ENDCG
        }
    }
    Fallback Off
}
