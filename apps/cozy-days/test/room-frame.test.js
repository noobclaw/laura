import test from 'node:test';
import assert from 'node:assert/strict';
import {roomFrame,FLOOR_ROWS} from '../src/room-frame.js';
test('room fills the viewport while its furniture stays above the item envelope',()=>{
 for(const row of Object.values(FLOOR_ROWS))for(const center of [[0,-800],[200,-100],[-100,1300]])for(const viewExtent of [[1400,2600],[2300,800],[800,3600]]){
  const floorBoundary=row/1448,extent=[1440,1560],floorTop=200;
  const pose=roomFrame({extent,center,viewExtent,floorTop,floorBoundary,clearance:40});
  const boundary=pose.at[1]+extent[1]*(.5-floorBoundary)*pose.scale[1];
  assert.ok(Math.abs(boundary-240)<1e-8);
  assert.ok(pose.at[1]+extent[1]/2*pose.scale[1]>=center[1]+viewExtent[1]/2-1e-8);
  assert.ok(extent[0]*pose.scale[0]/2>=Math.abs(center[0])+viewExtent[0]/2-1e-8);
 }
});
