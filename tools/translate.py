"""Makes NewShell/Localization from translations.txt and plurals.txt, and stops if any text in the app is missing.
Run from the ios folder: python tools/translate.py"""
import os,re,sys,plistlib
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import strings
OUT=strings.R+'NewShell/Localization/';H=os.path.dirname(os.path.abspath(__file__))+'/'
LANG=['en','es','fr','de','pt-BR']
PHOTO=['Saves your crab picture to your photos.','Guarda la imagen de tu cangrejo en tus fotos.',"Enregistre l'image de ton crabe dans tes photos.",'Speichert das Bild deiner Krabbe in deinen Fotos.','Salva a imagem do seu caranguejo nas suas fotos.']
T={};P={};bad=[]
for l in open(H+'translations.txt',encoding='utf-8'):
    c=l.rstrip('\n').replace('\\n','\n').split('|')
    if len(c)!=5:bad.append(('columns',c[0]));continue
    if c[0] in T:bad.append(('twice',c[0]))
    T[c[0]]=c
    for x in c:
        if re.findall('%@|%lld',x)!=re.findall('%@|%lld',c[0]):bad.append(('placeholders',c[0],x))
        if not x.strip():bad.append(('empty',c[0]))
for l in open(H+'plurals.txt',encoding='utf-8'):
    c=l.rstrip('\n').split('|');assert len(c)==6,c;P[c[0]]=[x.split(';') for x in c[1:]]
K=set(strings.keys())-{'%lld'}
bad+=[('missing',k) for k in K-set(T)-set(P)]+[('not used',k) for k in (set(T)|set(P))-K]
if bad:sys.exit('\n'.join(map(str,bad)))
q=lambda s:'"'+s.replace('\\','\\\\').replace('"','\\"').replace('\n','\\n')+'"'
for i,g in enumerate(LANG):
    d=OUT+g+'.lproj/';os.makedirs(d,exist_ok=True)
    open(d+'Localizable.strings','w',encoding='utf-8',newline='\n').write(''.join(f'{q(k)} = {q(v[i])};\n' for k,v in T.items()))
    open(d+'InfoPlist.strings','w',encoding='utf-8',newline='\n').write(f'"NSPhotoLibraryAddUsageDescription" = {q(PHOTO[i])};\n')
    plistlib.dump({k:{'NSStringLocalizedFormatKey':'%#@n@','n':{'NSStringFormatSpecTypeKey':'NSStringPluralRuleType','NSStringFormatValueTypeKey':'lld','one':v[i][0],'other':v[i][1]}} for k,v in P.items()},open(d+'Localizable.stringsdict','wb'))
print(len(T)+len(P),'texts in',len(LANG),'languages')
