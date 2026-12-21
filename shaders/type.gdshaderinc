// Five columns of seven bits per letter. Symbols face the camera at every yaw.
float glyph(vec2 uv, int id) {
	ivec4 a = ivec4(0,0,96,0);
	int e = 0;
	if(id==1){a=ivec4(8,4,8,16);e=8;} // ~
	if(id==2){a=ivec4(8,8,8,8);e=8;} // -
	if(id==3){a=ivec4(64,32,16,8);e=4;} // /
	if(id==4){a=ivec4(4,8,16,32);e=64;}
	if(id==5){a=ivec4(20,127,20,127);e=20;}
	if(id==6){a=ivec4(8,8,62,8);e=8;}
	if(id==7){a=ivec4(8,4,2,4);e=8;}
	if(id==8){a=ivec4(20,8,62,8);e=20;}
	if(id==9){a=ivec4(36,36,36,36);e=36;}
	if(id==10){a=ivec4(62,65,93,85);e=94;}
	if(id==11){a=ivec4(0,0,54,0);}
	if(id==12){a=ivec4(2,4,8,4);e=2;}
	if(id==13){a=ivec4(3,4,120,4);e=3;}
	if(id==14){a=ivec4(0,3,124,0);}
	if(id==15){a=ivec4(0,120,7,0);}
	if(id==16){a=ivec4(28,34,34,34);e=28;}
	if(id==17){a=ivec4(6,24,96,24);e=6;}
	ivec2 cell=ivec2(floor(uv*vec2(6.0,9.0)));
	if(cell.x<0 || cell.y<0 || cell.x>=5 || cell.y>=7) return 0.;
	int col = cell.x==4 ? e : a[clamp(cell.x,0,3)];
	return float((col >> cell.y) & 1);
}
