-- Pure layout math shared by the client and automated viewport tests.
local L={}
function L.measure(width,height,panelOpen)
 local compact=width<760
 local header=compact and 96 or 76
 local bottom=compact and 126 or 76
 local panelWidth=compact and math.max(280,width-24) or math.min(408,width*.38)
 local viewWidth=width-24-(panelOpen and not compact and panelWidth+12 or 0)
 local viewHeight=math.max(80,height-header-bottom-44)
 local zoom=math.min(viewWidth/960,viewHeight/420)
 return {compact=compact,header=header,bottom=bottom,panelWidth=panelWidth,
  viewWidth=viewWidth,viewHeight=viewHeight,zoom=zoom,
  worldX=(viewWidth-960*zoom)/2,worldY=(viewHeight-420*zoom)/2-76*zoom}
end
function L.toWorld(px,py,originX,originY,zoom)
 return (px-originX)/zoom,(py-originY)/zoom
end
return L
