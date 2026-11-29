shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent = vec2(88.0,88.0);
uniform float radius = 44.0;
uniform vec4 clay : source_color = vec4(0.98,0.93,0.80,1.0);
uniform float pressed = 0.0;
uniform float hover = 0.0;
uniform float opacity = 1.0;

float distance_to_face(vec2 point,vec2 half_size,float rounding) {
	vec2 q=abs(point)-half_size+rounding;
	return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-rounding;
}

void fragment() {
	vec2 half_size=extent*.5-vec2(1.5,4.0);
	float curve=min(radius,min(half_size.x,half_size.y));
	vec2 p=(UV-.5)*extent+vec2(0.0,1.0-pressed*2.5);
	float d=distance_to_face(p,half_size,curve);
	float body_d=distance_to_face(p-vec2(0.0,3.0-pressed*2.0),half_size,curve);
	float body_alpha=1.0-smoothstep(-.7,.7,body_d);
	float alpha=1.0-smoothstep(-.7,.7,d);
	float dx=distance_to_face(p+vec2(.5,0.0),half_size,curve)-distance_to_face(p-vec2(.5,0.0),half_size,curve);
	float dy=distance_to_face(p+vec2(0.0,.5),half_size,curve)-distance_to_face(p-vec2(0.0,.5),half_size,curve);
	vec2 edge_normal=normalize(vec2(dx,dy)+vec2(.0001));
	float bevel=1.0-smoothstep(0.0,5.5,-d);
	float light=dot(edge_normal,normalize(vec2(-.65,-.75)));
	float tone=1.0+light*bevel*.16-dot(p/extent,vec2(.035,.055))+hover*.025-pressed*.025;
	float grain=(fract(sin(dot(floor(UV*extent*1.5),vec2(12.9898,78.233)))*43758.5453)-.5)*.007;
	vec3 face=clay.rgb*(tone+grain);
	face+=vec3(.11,.10,.07)*pow(max(light,0.0),2.0)*bevel;
	vec3 body=clay.rgb*vec3(.70,.67,.60);
	COLOR=vec4(mix(body,face,alpha),max(alpha,body_alpha)*clay.a*opacity);
}
