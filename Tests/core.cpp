#include "../Native/chess.hpp"
#include "../Native/Core.h"
#include <iostream>
using namespace chess;
long perft(Board& b,int d){
 Movelist list; movegen::legalmoves(list,b);
 if(d==1)return list.size();
 long n=0;
 for(auto m:list){b.makeMove(m);n+=perft(b,d-1);b.unmakeMove(m);}
 return n;
}
int main(){
 Board b;
 for(auto d:{1,2,3,4}){long n=perft(b,d);std::cout<<n<<" ";if(n!=std::array<int,5>{0,20,400,8902,197281}[d])return 1;}
 b.setFen("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1");
 for(auto d:{1,2,3}){long n=perft(b,d);std::cout<<n<<" ";if(n!=std::array<int,4>{0,48,2039,97862}[d])return 2;}
 std::cout<<ob_moves("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2","e5d6");
}
