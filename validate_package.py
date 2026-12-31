#!/usr/bin/env python3
"""Structural checks only. This does not compile Swift or validate Apple APIs."""
from pathlib import Path
import json, re, plistlib, xml.etree.ElementTree as ET
from PIL import Image
root = Path(__file__).resolve().parent
source = (root/'Gather.xcodeproj/project.pbxproj').read_text()
source = re.sub(r'^//.*$', '', source, flags=re.M)
tokens = re.findall(r'"(?:\\.|[^"\\])*"|[{}()=;,]|[0-9]+', source)
i=0
def take():
 global i
 value=tokens[i]; i+=1; return value
def parse():
 token=take()
 if token=='{':
  result={}
  while tokens[i]!='}':
   key=json.loads(take()); assert take()=='='; result[key]=parse(); assert take()==';'
  take(); return result
 if token=='(':
  result=[]
  while tokens[i]!=')':
   result.append(parse())
   if tokens[i]==',': take()
  take(); return result
 return json.loads(token)
project=parse(); assert i==len(tokens)
objects=project['objects']
assert project['rootObject'] in objects
for obj in objects.values():
 for key in ['buildConfigurationList','fileRef','mainGroup','productRefGroup','productReference','target','targetProxy','containerPortal','remoteGlobalIDString']:
  if key in obj: assert obj[key] in objects, (key,obj[key])
 for key in ['children','buildConfigurations','buildPhases','dependencies','targets','files']:
  for ref in obj.get(key,[]): assert ref in objects, (key,ref)
for group in [v for v in objects.values() if v['isa']=='PBXGroup' and 'path' in v]:
 for child in group['children']:
  assert (root/group['path']/objects[child]['path']).exists()
for path in root.rglob('*.plist'):
 plistlib.loads(path.read_bytes())
for path in root.rglob('*.xcscheme'):
 tree=ET.parse(path)
 for ref in tree.findall('.//BuildableReference'):
  assert ref.attrib['BlueprintIdentifier'] in objects
for path in root.rglob('Contents.json'):
 asset=json.loads(path.read_text())
 for icon in asset.get('images',[]):
  image=path.parent/icon['filename']
  with Image.open(image) as im:
   assert im.size==(1024,1024); assert im.mode=='RGB'
assert len([v for v in objects.values() if v['isa']=='PBXNativeTarget'])==2
assert len(list((root/'Tests').glob('*.swift')))==1
print('PASS: project references, source paths, target graph, plist parsing, scheme references, and icon assets.')
print('NOT RUN: Swift compilation, Swift tests, UI rendering, Siri, signing, Watch transport, and device tests.')
