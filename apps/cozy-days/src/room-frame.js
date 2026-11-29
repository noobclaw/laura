// Keep the room/floor boundary above the original resolved item envelope.
// This changes background composition only; no token pose or picking data changes.
export const FLOOR_ROWS=Object.freeze({playroom:430,garage:460,porch:505,kitchen:470,laundry:518,garden:530,studio:460,market:475});
export function roomFrame({extent:[width,height],center,viewExtent,floorTop,floorBoundary,clearance}){
 const boundary=floorTop+clearance;
 const top=center[1]+viewExtent[1]/2;
 const scaleY=Math.max(1,(top-boundary)/(height*floorBoundary));
 return {
  scale:[Math.max(1,(Math.abs(center[0])+viewExtent[0]/2)*2/width),scaleY,1],
  at:[0,boundary-height*(.5-floorBoundary)*scaleY,0],
  boundary
 };
}
