using UnityEngine;
using System.Collections.Generic;
namespace Frontier.Tools {
 public sealed class FrontierMeter:MonoBehaviour {
  public GameObject original, trimmed;
  public int initialCount, remaining;
  readonly List<float> samples=new List<float>(1024);
  readonly string[] results=new string[3];
  readonly string[] labels={"Original","Lite","No grass"};
  int mode=1, test=-1;
  float time, since, instant;
  int frames;
  bool hidden;
  void Set(int i){
   mode=i; original.SetActive(i==0); trimmed.SetActive(i==1);
   time=0;since=0;frames=0;samples.Clear();
  }
  void Update(){
   float dt=Time.unscaledDeltaTime;
   since+=dt;frames++;
   if(since>.6f){instant=frames/since;since=0;frames=0;}
   if(test<0)return;
   time+=dt;
   if(time<1.5f)return;
   samples.Add(dt);
   if(time<5.5f||samples.Count<8)return;
   samples.Sort();
   float total=0;foreach(float d in samples)total+=d;
   float p95=samples[Mathf.CeilToInt(.95f*samples.Count)-1]*1000;
   results[test]=$"{labels[test]}   {samples.Count/total:F1} fps   p95 {p95:F1} ms";
   Debug.Log("[Frontier] "+results[test]+"  "+Screen.width+"x"+Screen.height);
   if(++test<3) Set(test);else{test=-1;Set(1);}
  }
  void OnGUI(){
   if(hidden){if(GUI.Button(new Rect(10,10,65,25),"Stats"))hidden=false;return;}
   GUI.Box(new Rect(10,10,344,165),"");
   GUI.Label(new Rect(22,15,330,22),$"FRONTIER   {Screen.width}x{Screen.height}    {instant:F0} fps   {labels[mode]}");
   GUI.Label(new Rect(22,36,330,22),$"Tufts  {initialCount} -> {remaining}     (trees unchanged)");
   if(test<0){
    if(GUI.Button(new Rect(20,60,103,25),"Compare")){System.Array.Clear(results,0,3);test=0;Set(0);}
    if(GUI.Button(new Rect(128,60,114,25),"Switch mode"))Set((mode+1)%3);
    if(GUI.Button(new Rect(248,60,90,25),"Hide"))hidden=true;
   }else if(GUI.Button(new Rect(20,60,315,25),$"Cancel    {test+1}/3    {time:F1}s")){test=-1;Set(1);}
   for(int i=0;i<3;i++)GUI.Label(new Rect(22,88+i*24,322,24),results[i]??"");
  }
 }
}
