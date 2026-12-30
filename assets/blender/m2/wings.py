import sys,os
sys.path.insert(0,os.path.dirname(__file__))
from studio import *
wings=[]
for s,name in ((-1,'wing_l'),(1,'wing_r')):
    for j,(length,rise,radius) in enumerate(((1.18,.44,.18),(1.045,.172,.174),(.865,-.062,.16),(.654,-.287,.14),(.416,-.365,.105))):
        v=[];f=[]
        n=20
        for k in (-1,1):
            for i in range(n):
                a=tau*i/n
                t=.5+.5*cos(a)
                z=rise*t+.088*sin(t*pi)-j*.012+radius*sin(a)*(.73+.55*t)
                v.append((s*length*t,-.014*j-.085*sin(t*pi)+.015*k,z))
        for k in (-1,1):
            v.append((s*length*.53,-.014*j-.085+.078*k,rise*.53+.088-j*.012))
        for i in range(n):
            b=(i+1)%n
            f.extend([(i,b,40),(i,i+n,b+n,b),(b+n,i+n,41)]) 
        part(v,f if s>0 else [tuple(reversed(face)) for face in f],['F2CF88/FFF8DD','FFE4A7/FFFCED','F4CC83/FFF7DB','F4D69D/FFF6D9','EDC17D/FFE9BB'][j])
    wings.append(finish(name))
export('traveler','wings',wings,800)
scene.view_settings.exposure=-.55
render('wings',(0,-5,1),(0,0,.08),2.75,1050,490)
