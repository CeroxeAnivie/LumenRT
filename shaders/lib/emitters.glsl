#ifndef LF_EMITTERS
#define LF_EMITTERS
// Four ranked candidates per 4^3 receiver tile. Anchor the tiles in world space, not view space.
const ivec3 TILES=ivec3(25,17,25);
const float SOURCE_RANGE=11.;
ivec3 tileShift(){return ivec3(mod(floor(cameraPosition),4.));}
ivec3 lightTile(ivec3 c){return (c+tileShift())/4;}
ivec3 slotAt(ivec3 tile,int i){return ivec3(tile.x*4+i,tile.yz);}
uint sourceIndex(ivec3 c){return uint(c.x+96*(c.y+64*c.z));}
ivec3 fromIndex(uint b){uint a=b&1048575u;return ivec3(a%96u,(a/96u)%64u,a/6144u);}
float lightFalloff(float d2){float r=sat(1.-d2/(SOURCE_RANGE*SOURCE_RANGE));return 8.8*r*r/(d2+.63);}
#endif
