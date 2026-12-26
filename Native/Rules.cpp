#include "Core.h"
#include "chess.hpp"
using namespace chess;
using namespace std;
extern "C" const char *ob_moves(const char* fen,const char* move){
 static thread_local string result;
 try {
 Board b;
 if(!b.setFen(fen) || b.isAttacked(b.kingSq(~b.sideToMove()),b.sideToMove()) || b.checkers().count()>2) return "";
 Movelist moves;
 movegen::legalmoves(moves,b);
 if(*move){
 bool found=false;
 for(auto m:moves) if(uci::moveToUci(m)==move){
 b.makeMove<true>(m);found=true;break;
 }
 if(!found)return "";
 moves.clear();movegen::legalmoves(moves,b);
 }
 result=b.getFen()+"|"+(moves.empty()?(b.inCheck()?"Checkmate":"Stalemate"):b.isInsufficientMaterial()?"Dead position":b.halfMoveClock()>=150?"75-move draw":b.inCheck()?"Check":"");
 for(auto m:moves)result+="|"+uci::moveToUci(m)+":"+uci::moveToSan(b,m);
 return result.c_str();
 }catch(...){return "";}
}
