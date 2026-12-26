// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/friends_service.dart';

const cyan = Color(0xff49edff);
const night = Color(0xff030d14);
const ember = Color(0xffff823b);

class NeonPanel extends StatelessWidget {
  const NeonPanel(this.child, {super.key, this.hero = false, this.wave = false});
  final Widget child;
  final bool hero, wave;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Circuit(hero, wave),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), child: child),
  );
}

class _Circuit extends CustomPainter {
  const _Circuit(this.hero, this.wave);
  final bool hero, wave;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final d = math.min(13.0, math.min(w,h)/4);
    final p = Path()..moveTo(1,d)..lineTo(d,1)..lineTo(w*.30,1)
      ..lineTo(w*.34,6)..lineTo(w*.66,6)..lineTo(w*.70,1)..lineTo(w-d,1)
      ..lineTo(w-1,d)..lineTo(w-1,h-d)..lineTo(w-d,h-1)..lineTo(d,h-1)..lineTo(1,h-d)..close();
    c.drawPath(p,Paint()..shader=const RadialGradient(radius: .85,
      colors:[Color(0xff103747),night]).createShader(Offset.zero & size));
    final pen=Paint()..style=PaintingStyle.stroke..strokeWidth=1.3..color=cyan;
    c.save();
    c.clipPath(p);
    pen..strokeWidth=.6..color=const Color(0x2237d9ff);
    if(hero || wave) {
      for(double x=0;x<w;x+=15) { c.drawLine(Offset(x,0),Offset(x,h),pen); }
      for(double y=0;y<h;y+=15) { c.drawLine(Offset(0,y),Offset(w,y),pen); }
    }
    if(hero) {
      for(final side in [-1,1]) {
        c.save();
        c.translate(w/2,h/2);
        c.scale(side.toDouble(),1);
        for(int i=-4;i<=4;i++) {
          c.drawLine(Offset(52,i*9.0),Offset(w/2,i*23.0),pen);
        }
        for(final radius in [w*.30,w*.36,w*.46]) {
          c.drawArc(Rect.fromCircle(center:Offset.zero,radius:radius),-.57,1.14,false,pen..color=const Color(0x804dd8ee));
        }
        c.drawLine(Offset(60,0),Offset(w/2,0),pen..color=cyan..strokeWidth=1.5);
        c.drawCircle(Offset(w*.36,0),2,Paint()..color=ember);
        c.restore();
      }
    }
    if(wave) {
      for(double x=18;x<w-68;x+=3) {
        final t=x/w;
        final a=2+math.exp(-90*(t-.45)*(t-.45))*h*.31*(.5+.5*math.cos(x*1.7).abs());
        c.drawLine(Offset(x,h/2-a),Offset(x,h/2+a),pen..color=cyan..strokeWidth=1.5);
      }
    }
    c.restore();
    pen..color=cyan..strokeWidth=1.2;
    c.drawPath(p,pen);
    c.drawPath(p,pen..maskFilter=const MaskFilter.blur(BlurStyle.normal,3));
    pen..maskFilter=null..color=ember..strokeWidth=2;
    c.drawPath(Path()..moveTo(1,d+7)..lineTo(1,d)..lineTo(d,1)..lineTo(w*.16,1),pen);
    c.drawPath(Path()..moveTo(w-1,h-d-7)..lineTo(w-1,h-d)..lineTo(w-d,h-1)..lineTo(w*.84,h-1),pen);
  }
  @override
  bool shouldRepaint(_Circuit old) => old.hero!=hero || old.wave!=wave;
}

class _Hex extends CustomClipper<Path> {
  const _Hex();
  @override
  Path getClip(Size s) => Path()..addPolygon(List.generate(6,(i){
    final a=i*math.pi/3-math.pi/2;
    return Offset(s.width*(.5+.5*math.cos(a)),s.height*(.5+.5*math.sin(a)));
  }),true);
  @override
  bool shouldReclip(_Hex old)=>false;
}

class NeonPortrait extends StatelessWidget {
  const NeonPortrait(this.child,{super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(height:190,child:Stack(
    alignment:Alignment.bottomCenter,children:[
      const Positioned(left:0,right:0,top:0,height:163,child:NeonPanel(SizedBox.expand(),hero:true)),
      for(final item in const [(136.0,ember),(131.0,night),(125.0,cyan),(119.0,night)])
        ClipPath(clipper:const _Hex(),child:ColoredBox(color:item.$2,child:SizedBox.square(dimension:item.$1))),
      ClipPath(clipper:const _Hex(),child:SizedBox.square(dimension:114,child:child)),
    ],
  ));
}

class NeonStats extends StatefulWidget {
  const NeonStats(this.uid,this.viewer,{super.key});
  final String uid;
  final String? viewer;
  @override
  State<NeonStats> createState()=>_NeonStatsState();
}
class _NeonStatsState extends State<NeonStats> {
  Map<String,dynamic>? data;
  bool busy=false, failed=false;
  @override
  void initState(){super.initState();_refresh();}
  Future<void> _refresh([bool? liked]) async {
    if(busy || widget.viewer==null) return;
    setState((){busy=true;failed=false;});
    try {
      final result=await FriendsService().profileStats(widget.uid,liked:liked);
      if(mounted) setState(()=>data=result);
    } catch (_) {
      if(mounted) setState(()=>failed=true);
    } finally {if(mounted) setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context){
    final liked=data?['liked']==true;
    final canLike=widget.viewer!=null && widget.viewer!=widget.uid;
    return NeonPanel(Row(children:[
      Expanded(child:FittedBox(fit:BoxFit.scaleDown,child:Text('الأصدقاء  ${data?["friends"]??"—"}',
        style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:16)))),
      const SizedBox(height:22,child:VerticalDivider(color:Color(0xff286979))),
      Expanded(flex:1,child:TextButton(
        style:TextButton.styleFrom(padding:EdgeInsets.zero,minimumSize:const Size(0,36)),
        onPressed:busy || widget.viewer==null ? null : failed || !canLike ? ()=>_refresh() : ()=>_refresh(!liked),
        child:FittedBox(fit:BoxFit.scaleDown,child:Row(children:[
          if(busy) const SizedBox.square(dimension:14,child:CircularProgressIndicator(strokeWidth:1.5))
          else if(canLike) Icon(liked?Icons.favorite:Icons.favorite_border,color:liked?Colors.pinkAccent:cyan,size:18),
          Text(failed?' إعادة المحاولة':' عدد اللايكات  ${data?["likes"]??"—"}',
            style:const TextStyle(fontSize:15,color:Colors.white,fontWeight:FontWeight.bold)),
        ])),
      )),
    ]));
  }
}
