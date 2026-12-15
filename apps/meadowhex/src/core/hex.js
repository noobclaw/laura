export const directions=[[1,0],[0,1],[-1,1],[-1,0],[0,-1],[1,-1]]
export const key=(q,r)=>q+','+r
export const neighbor=(q,r,i)=>[q+directions[i][0],r+directions[i][1]]
export const opposite=i=>(i+3)%6
export const rotate=(edges,n=1)=>edges.map((_,i)=>edges[(i+6-n%6)%6])
export const distance=(q,r,x=0,y=0)=>Math.max(Math.abs(q-x),Math.abs(r-y),Math.abs(q+r-x-y))
export function frontier(board){
  const result=new Map()
  for(const {q,r} of Object.values(board)) for(let i=0;i<6;i++){
    const p=neighbor(q,r,i), id=key(...p)
    if(!board[id]) result.set(id,p)
  }
  return [...result.values()]
}
export function cluster(board,id,type){
  const seen=new Set()
  const fits=edge=>edge===type||edge==='wild'
  if(board[id]?.edges.some(fits)) seen.add(id)
  for(const k of seen){
    const {q,r,edges}=board[k]
    edges.forEach((edge,i)=>{
      const next=key(...neighbor(q,r,i))
      if(fits(edge)&&fits(board[next]?.edges[opposite(i)])) seen.add(next)
    })
  }
  return [...seen]
}
