from PIL import Image, ImageDraw, ImageFont
im=Image.new('RGB',(1120,480),'#f4f6f3');d=ImageDraw.Draw(im)
def t(x,y,s,z,col='#1c343b'):
 f=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',z,index=1)
 d.text((x,y),s,font=f,fill=col,anchor='mm')
for shift in (0,560):
 d.rounded_rectangle((shift+10,10,shift+550,470),22,fill='white')
 for j,(x,y) in enumerate([(2,0),(0,1),(1,1),(2,1),(3,1),(1,2)]):
  u,v=shift+72+x*105,83+y*102
  sel=j in [0,3] if shift else j==3
  d.rounded_rectangle((u,v,u+97,v+94),10,fill=('#b84828' if j==4 else '#147668') if j in [0,3,4] else '#dbe5e5')
  if j in [0,3,4]:t(u+49,v+45,{0:'A',3:'B',4:'C'}[j],42,'white')
 if shift:
  d.rounded_rectangle((shift+278,79,shift+383,284),14,outline='#133d40',width=7)
  t(shift+280,43,'A와 B를 묶으면',31)
  t(shift+280,423,'C는 혼자 남아.',31,'#b84828')
 else:
  t(280,43,'A와 C는 둘 다 B만 가능해.',29)
  t(280,423,'대각선으로는 못 붙여.',27)
im.save('NOESIS_08.png');im.resize((672,288)).save('small.png')
