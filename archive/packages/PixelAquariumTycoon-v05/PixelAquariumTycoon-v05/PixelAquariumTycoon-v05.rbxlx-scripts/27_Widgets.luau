local U={}
U.colors={ink='f3eedf',panel='e8e4d3',card='fffaf0',line='c6d1bb',text='284c45',muted='668176',mint='438a6d',gold='a87639'}
function U.frame(parent,x,y,w,h,color,z)
 local f=Instance.new('Frame');f.BorderSizePixel=0;f.Position=UDim2.fromOffset(x,y);f.Size=UDim2.fromOffset(w,h)
 f.BackgroundColor3=Color3.fromHex(color or U.colors.panel);f.ZIndex=z or 30;f.Parent=parent;return f
end
function U.text(parent,text,x,y,w,h,size,color,z)
 local f=Instance.new('TextLabel');f.BackgroundTransparency=1;f.Position=UDim2.fromOffset(x,y);f.Size=UDim2.fromOffset(w,h)
 f.Text=text;f.Font=Enum.Font.GothamMedium;f.TextSize=size or 14;f.TextColor3=Color3.fromHex(color or U.colors.text)
 f.TextWrapped=true;f.TextXAlignment=Enum.TextXAlignment.Left;f.TextYAlignment=Enum.TextYAlignment.Center
 f.ZIndex=z or 32;f.Parent=parent;return f
end
function U.button(parent,text,x,y,w,callback,h)
 local b=Instance.new('TextButton');b.Position=UDim2.fromOffset(x,y);b.Size=UDim2.fromOffset(w,h or 44)
 b.BorderSizePixel=0;b.BackgroundColor3=Color3.fromHex('c0dcb2');b.TextColor3=Color3.fromHex(U.colors.text)
 b.Text=text;b.TextSize=14;b.TextWrapped=true;b.Font=Enum.Font.GothamMedium;b.ZIndex=35;b.Parent=parent
 b.Activated:Connect(callback);return b
end
function U.field(parent,title,value,x,y,w)
 U.text(parent,title,x,y,w,20,12,U.colors.muted)
 local b=Instance.new('TextBox');b.Position=UDim2.fromOffset(x,y+24);b.Size=UDim2.fromOffset(w,44)
 b.BackgroundColor3=Color3.fromHex('fffaf0');b.BorderSizePixel=0;b.TextColor3=Color3.fromHex(U.colors.text)
 b.Text=tostring(value);b.Font=Enum.Font.GothamMedium;b.TextSize=16;b.ClearTextOnFocus=false;b.ZIndex=35;b.Parent=parent;return b
end
return U
