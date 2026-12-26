from PIL import Image,ImageDraw
import json,pathlib
for w in (True,False):
 for p in 'pnbrqk':
  im=Image.new('RGBA',(400,400)); d=ImageDraw.Draw(im)
  ink='#20271f'; fill='#fffdf2' if w else ink; edge=ink if w else '#d6dfcb'
  def poly(a):
   pts=[(x*4,y*4) for x,y in a];d.polygon(pts,fill);d.line(pts+[pts[0]],ink,13,joint='curve')
  def line(a,width=10):
   d.line([(x*4,y*4) for x,y in a],edge,width,joint='curve')
  def circle(x,y,r):
   d.ellipse(((x-r)*4,(y-r)*4,(x+r)*4,(y+r)*4),fill,ink,12)
  if p=='p':
   poly([(23,82),(26,71),(36,60),(40,46),(34,42),(43,33),(57,33),(66,42),(60,46),(64,60),(74,71),(77,82)])
   circle(50,32,15);line([(36,48),(64,48)])
  if p=='n':
   poly([(20,81),(23,70),(37,58),(45,45),(27,52),(16,43),(20,35),(33,23),(34,11),(46,18),(55,13),(56,21),(67,27),(75,39),(80,57),(80,82)])
   line([(53,26),(62,31),(69,43),(73,60)],9);line([(35,32),(41,30)],14);line([(20,43),(25,40)])
  if p=='r':
   poly([(22,82),(30,70),(33,43),(22,35),(22,16),(34,16),(34,26),(44,26),(44,16),(56,16),(56,26),(66,26),(66,16),(78,16),(78,35),(67,43),(70,70),(78,82)])
   line([(29,41),(71,41)]);line([(31,68),(69,68)])
  if p in 'bqk':
   poly([(20,82),(34,67),(38,49),(62,49),(66,67),(80,82)])
   if p=='b':
    circle(50,15,6);poly([(35,57),(30,44),(33,34),(50,17),(67,34),(70,44),(65,57)]);line([(60,27),(46,44)],14)
   if p=='k':
    poly([(46,34),(46,22),(38,22),(38,16),(46,16),(46,9),(54,9),(54,16),(62,16),(62,22),(54,22),(54,34)])
    poly([(33,57),(20,42),(20,33),(27,27),(38,27),(50,34),(62,27),(73,27),(80,33),(80,42),(67,57)])
    line([(50,35),(50,48)])
   if p=='q':
    poly([(30,56),(15,24),(36,40),(33,17),(45,36),(50,13),(55,36),(67,17),(64,40),(85,24),(70,56)])
    for x,y in [(15,24),(33,17),(50,13),(67,17),(85,24)]:circle(x,y,5)
   line([(32,55),(68,55)]);line([(33,65),(67,65)])
  x=25 if p=='p' else 19
  poly([(x-3,88),(x,79),(100-x,79),(103-x,88)])
  if not w:line([(x+1,78),(99-x,78)],8)
  im.resize((200,200),Image.Resampling.LANCZOS).save('Resources/'+('light' if w else 'dark')+p+'.png')
  if w and p=='n':
   dest=pathlib.Path('App/Assets.xcassets/AppIcon.appiconset');dest.mkdir(parents=True,exist_ok=True)
   bg=Image.new('RGB',(1024,1024),'#40583d');g=ImageDraw.Draw(bg)
   g.rectangle((0,512,512,1024),'#4c6747');g.rectangle((512,0,1024,512),'#4c6747')
   piece=im.resize((900,900),Image.Resampling.LANCZOS);bg.paste(piece,(62,62),piece);bg.save(dest/'Icon.png')
   info=dict(version=1,author='xcode')
   (dest/'Contents.json').write_text(json.dumps(dict(images=[dict(filename='Icon.png',idiom='universal',platform='ios',size='1024x1024')],info=info)))
   (dest.parent/'Contents.json').write_text(json.dumps(dict(info=info)))
