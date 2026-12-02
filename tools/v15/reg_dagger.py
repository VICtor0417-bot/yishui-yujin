import json,sys
p=sys.argv[1]
d=json.load(open(p,encoding='utf-8'))
a=d['animations']
for n in ["idle","light","light2","heavy","dash","guard","jump","skill","hurt"]:
    e=dict(a[n]); e['file']='res://assets/characters/jingke/dagger/%s.png'%n
    a[n+'_dagger']=e
json.dump(d,open(p,'w',encoding='utf-8'),ensure_ascii=False,indent=2)
