import chess,json,pathlib
courses=json.loads(pathlib.Path('Resources/Courses.json').read_text(encoding='utf8'))
assert len(courses)==8
for c in courses:
 assert len(c['alternatives'])==len(c['guides'])==3 and len(c['line'].split())==len(c['notes'])
 for line in [c['line'],*c['alternatives'],c['transfer']]:
  b=chess.Board()
  for san in line.split():
   m=b.parse_san(san)
   assert b.san(m)==san,(c['title'],san,b.san(m))
   b.push(m)
 print(c['title'],'OK')
import re
ideas=re.findall(r'Principle\("[^"]+","([^"]+)"',pathlib.Path('App/Learn.swift').read_text(encoding='utf8'))
assert len(ideas)==12
for line in ideas:
 b=chess.Board()
 for san in line.split():
  m=b.parse_san(san)
  assert b.san(m)==san
  b.push(m)
print(len(ideas),'foundational positions OK')
