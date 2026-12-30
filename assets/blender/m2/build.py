import sys,os
sys.path.insert(0,os.path.dirname(__file__))
from studio import *
wood='986448/DCA469'
trim='B57D48/E7B879'
oak='805742/B88054'
stone='A09489/D8CDB6'
pale='BBAFA1/EDE2C9'
gold='C38C49/F9D788'
leaf='56815D/B5C979'
items=[]
def done(n):
    o=finish(n)
    sizes={'lantern_post':(None,None,1.6),'bench':(1.4,.5,.8),'planter':(None,None,.6),'roof_slats':(4.4,4.4,.3),'wall_door':(2,.24,2.2)}
    if n in sizes:
        for j,length in enumerate(sizes[n]):
            axis=[v.co[j] for v in o.data.vertices]
            offset=0 if j==2 or n in ("lantern_post","planter") else (min(axis)+max(axis))*.5
            for v in o.data.vertices:v.co[j]=(v.co[j]-offset)*((length or max(axis)-min(axis))/(max(axis)-min(axis)))
    items.append([o])
    if 'sample' not in sys.argv:export('build',n,[o],800)
def frame(door):
    if door:
        a=[(-.997,0),(-.65,0)]+[(-.65*cos(i*pi/16),1.85+.225*sin(i*pi/16)) for i in range(17)]+[(.65,0),(.997,0),(.997,2.2),(-.997,2.2)]
        n=len(a)
        f=[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
        part([(x,y,z) for y in (-.099,.099) for x,z in a],f,wood,.052,2)
        for x in (-.825,.825):
            for z in (.1,1.67):box(x,0,z,.36,.24,.104,trim,.025,1)
    else:
        n=16
        a=[]
        for r in (0,.54):
            for i in range(n):
                t=tau*i/n
                k=r or 1/max(abs(cos(t)),abs(sin(t)))
                a.append((k*cos(t),1.1+k*sin(t)*(1 if r else 1.1)))
        f=[]
        for i in range(n):
            j=(i+1)%n
            for l,h in ((0,1),(1,3),(3,2),(2,0)):f.append((l*n+i,l*n+j,h*n+j,h*n+i))
        part([(x,y,z) for y in (-.1,.1) for x,z in a],f,wood,.042,2)
        rows=[(.492,-.09),(.52,-.12),(.575,-.12),(.605,-.09),(.605,.09),(.575,.12),(.52,.12),(.492,.09)]
        part([(r*cos(i*tau/20),y,1.1+r*sin(i*tau/20)) for r,y in rows for i in range(20)],[(j*20+i,((j+1)%8)*20+i,((j+1)%8)*20+(i+1)%20,j*20+(i+1)%20) for i in range(20) for j in range(8)],gold)
    done('wall_door' if door else 'wall_window')
frame(False)
frame(True)
if 'sample' in sys.argv:
    board('openings',items,2)
    sys.exit(0)
for stonework in (False,True):
    c,d,suffix=(stone,pale,'stone') if stonework else (wood,trim,'wood')
    for wall in (False,True):
        rows=3 if stonework else 5
        for j in range(rows):
            cuts=([-1,-.36,.36,1] if j%2 else [-1,0,1]) if stonework else [-1,1]
            for k,(a,b) in enumerate(zip(cuts,cuts[1:])):
                color=c if (j+k)%3 else d
                if wall:box((a+b)/2,0,2.2*j/rows,b-a,.24,2.2/rows,color,.045)
                else:box((a+b)/2,-1+(2*j+1)/rows,0,b-a,2/rows,.2,color,.036)
        done(('wall_' if wall else 'floor_')+suffix)
    rod((0,0,.045),(0,0,2.155),.133,c,16)
    for z in (0,2.04):
        rod((0,0,z),(0,0,z+.16),.158,d,16)
        rod((0,0,z+.064),(0,0,z+.097),.161,gold,16)
    done('pillar_'+suffix)
for j in range(3):
    r=3-j*.81
    z=j*.49
    spin((0,0,z),[(r-.10,0),(r-.045,.014),(r,.078),(r-.038,.17),(r-.65,.53),(.34 if j==2 else r-1,.82 if j==2 else .63)],['B78348/EDC27D','C59455/F1CD82','B8864C/F6D78E'][j],20)
done('roof_thatch')
spin((0,0,0),[(2.867,0),(2.89,.029),(2.9,.096),(2.875,.19),(2.79,.24)]+[(2.8*cos(i*pi/20),.21+1.39*sin(i*pi/20)) for i in range(1,10)]+[(0,1.6)],stone,24)
rod((0,0,1.485),(0,0,1.59),.46,pale,16)
done('roof_dome')
for x in (-1.62,1.62):box(x,0,0,.24,4.4,.14,oak,.047,1)
for i in range(7):box(0,(i-3)*.67,.13,4.4,.38,.17,wood if i%2 else trim,.056,1)
for x,y in ((1.8,1.66),(-1.7,-1.66)):
    for j in (-1,1):oval((x+j*.13,y,.215),(.135,.08,.31),leaf,8,5,(.7*j,1,0),'foliage')
done('roof_slats')
for x in (-.9,0,.9):
    box(x,0,0,.2,.2,.8,oak,.065)
    rod((x,0,.63),(x,0,.7),.10,gold,8)
for z in (.17,.485):box(0,0,z,1.87,.109,.14,wood,.044)
done('fence')
spin((0,0,0),[(.18,0),(.215,.035),(.21,.08),(.165,.11),(.15,.16),(.075,.19),(.055,.95),(.049,1.3)],oak)
def hook(j):
    a=pi*j/10
    return (.22-.22*cos(a),0,1.28+.26*sin(a))
v=[]
for i in range(10):
    a=i*pi/10
    for j in range(8):
        t=j*tau/8
        v.append(V(hook(i))+V((cos(a)*cos(t),sin(t),-sin(a)*cos(t)))*.057)
f=[(i*8+j,i*8+(j+1)%8,i*8+8+(j+1)%8,i*8+8+j) for i in range(9) for j in range(8)]
part(v,f+[tuple(reversed(range(8))),tuple(range(72,80))],wood)
x=hook(9)[0]
rod((x,0,1.29),(x,0,1.45),.029,gold,8)
spin((x,0,0),[(.1,.88),(.15,.912),(.138,.965),(.17,1.21),(.193,1.23),(.15,1.274),(.061,1.331),(.034,1.343)],wood,12)
oval((x,0,1.083),(.175,.175,.155),'FFB852/FFF3BD',12,6,kind='glow')
done('lantern_post')
for x in (-.555,.555):
    for y in (-.17,.17):box(x,y,0,.106,.108,.75 if y<0 else .415,oak,.033,1)
for y in (-.125,.125):box(0,y,.344,1.4,.25,.096,trim,.033)
for z in (.533,.684):box(0,-.185,z,1.38,.105,.116,wood,.04)
done('bench')
spin((0,0,0),[(.28,0),(.31,.032),(.291,.07),(.14,.105),(.091,.16),(.075,.48),(.12,.545),(.29,.59),(.31,.62)],oak,16)
rod((0,0,.59),(0,0,.7),.5,trim,24)
rod((0,0,.554),(0,0,.609),.412,wood,20)
done('table')
spin((0,0,0),[(.114,0),(.133,.023),(.157,.21),(.177,.22),(.18,.265),(.166,.28),(.146,.274),(.14,.244)],'AB5F49/EFA876',14)
rod((0,0,.223),(0,0,.255),.143,'6A493B')
for j in range(7):
    a=tau*j/7
    d=.158 if j%2 else .089
    oval((cos(a)*d*.65,sin(a)*d*.65,.36 if j%2 else .41),(.075,.042,.167 if j%2 else .21),leaf if j%2 else '467E61/94BF73',7,6,(cos(a)*d,sin(a)*d,.089 if j%2 else .19),'foliage')
done('planter')
board('build',items,4)
