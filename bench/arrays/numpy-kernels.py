import numpy as np,time
def best(runs,f):
    b=1e9
    for _ in range(runs):
        s=time.perf_counter(); f(); b=min(b,time.perf_counter()-s)
    return round(b*1e6)
for n in (10000,1000000):
    i=np.arange(n); a=(i%7)*1.0; b=(i%5)*1.0; c=np.full(n,.5); r=np.zeros(n)
    print('numpy a*b+2.5*c-a',n,best(30,lambda:a*b+2.5*c-a),'us; sum',best(30,lambda:a.sum()),(a*b+2.5*c-a).sum())
i=np.arange(512*512); a=((i%7)*1.0).reshape(512,512); b=((i%5)*1.0).reshape(512,512)
print('numpy matmul 512',best(5,lambda:a@b),'us',(a@b).sum())
