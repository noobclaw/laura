package com.laura.lathewise

import kotlin.math.*

fun moreTool(tool: String,mode: String,v: List<Double>,dialect: String): ToolResult {
    val values=mutableListOf<Pair<String,String>>()
    val lines=mutableListOf<String>()
    fun value(key: String,x: Double) { values+=key to fmt(x) }
    var clear=100.0
    var safe=5.0
    when(tool) {
        "Worm" -> {
            val (m,d,starts,length,width)=v
            require(m>0 && d>2.4*m && starts in 1.0..20.0 && starts%1==0.0 && length>0)
            val pitch=PI*m
            val lead=pitch*starts
            val root=pitch/2-2.4*m*tan(PI/9)
            require(width>0 && width<=root && 2.2*m/0.15<=400)
            val top=d+2*m
            clear=top+4;safe=6+(starts-1)*pitch+lead
            value("Axial pitch πm",pitch);value("Lead",lead);value("Tip Ø da1",top);value("Root Ø df1",d-2.4*m)
            value("Root space (max tool tip)",root);value("Lead angle γ",Math.toDegrees(atan(starts*m/d)))
            value("Normal thickness (caliper)",pitch/2*cos(atan(starts*m/d)))
            lines+=header(dialect,"WORM")+listOf("T0303","M03 S100")
            repeat(starts.toInt()) { k ->
                val zs=6+k*pitch
                val total=2.2*m
                for(i in 1..ceil(total/0.15).toInt()) {
                    val depth=min(total,i*0.15)
                    val offset=max(0.0,(root+2*(total-depth)*tan(PI/9)-width)/2-if(depth<total) 0.05 else 0.0)
                    val positions=if(offset>0.0005) listOf(zs,zs+offset,zs+lead-offset) else listOf(zs)
                    positions.forEach { z ->
                        lines+="G00 X${nc(clear)} Z${nc(z)}"
                        lines+="G92 X${nc(top-2*depth)} Z${nc(-length-3)} F${fmt(lead,4)}"
                    }
                }
            }
        }
        "Dovetail groove" -> {
            val d=v[0];val h=v[1];val w=v[2];val angle=v[3];val z=v[4];val blade=v[5]
            require(minOf(d,h,w,blade)>0 && angle>20 && angle<90 && blade<=w)
            val u=h/tan(Math.toRadians(angle));val inside=mode=="ID"
            val bottom=d+(if(inside) 2 else -2)*h
            require(blade-2*u>0.5 && bottom>0)
            clear=d+if(inside) -2 else 2
            require(clear>0)
            val mid=z-(w+blade)/2
            value("Bottom width",w+2*u);value("Bottom Ø",bottom);value("Undercut per side",u)
            value("Left bottom corner Z",z-w-u);value("Right bottom corner Z",z+u)
            lines+=header(dialect,"DOVETAIL")+listOf("(ROUGH THE OPENING FIRST)","T0404","M03 S300","G00 X${nc(clear)} Z${nc(mid)}",
                "G01 X${nc(bottom)} F0.05","G01 Z${nc(z-w-u)}","G01 Z${nc(z+u-blade)}","G01 Z${nc(mid)}","G01 X${nc(clear)} F0.2")
        }
        "Knurling" -> {
            val (m,d,l)=v
            val h=mapOf(0.2 to 0.132,0.3 to 0.198,0.4 to 0.264,0.5 to 0.326).getValue(m)
            require(d>2 && l>0)
            val lo=d-1.6*m;val hi=d-0.8*m
            val minTeeth=ceil(lo/m-1e-9).toInt();val maxTeeth=floor(hi/m+1e-9).toInt()
            val blank=if(minTeeth<=maxTeeth) ((lo+hi)/(2*m)).roundToInt().coerceIn(minTeeth,maxTeeth)*m else (lo+hi)/2
            value("Pitch P = πm",PI*m);value("Pattern depth h",h);value("Suggested blank Ø",blank)
            clear=blank+4
            lines+=header(dialect,"KNURL")+listOf("T0505","M03 S80","G00 X${nc(clear)} Z-1.","G01 X${nc(d-2*h)} F0.05",
                "G01 Z${nc(-min(3.0,l))} F0.3","M05","M00 (CHECK PATTERN)","M03 S80","G01 Z${nc(-l)} F0.3","G01 Z2.","G00 X${nc(clear)}")
        }
        "Figure-8 oil groove" -> {
            val (d,h,l,lead,step)=v
            require(d>2 && minOf(h,l,lead,step)>0 && h/step<=200)
            clear=d-2;safe=10.0
            value("Turns over the length",l/lead)
            lines+=header(dialect,"OIL GROOVE")+listOf("T0606","M03 S60","G00 X${nc(clear)} Z10.")
            for(i in 1..ceil(h/step).toInt()) lines+=listOf("G00 X${nc(d+2*min(i*step,h))}","G32 Z${nc(-l)} F${nc(lead)}","G32 Z10. F${nc(lead)}","G00 X${nc(clear)}")
        }
        else -> {
            val d=v[0];val l=v[1];val angle=v[2];var step=v[3];val minStep=v[4];val shrink=v[5]
            require(minOf(d,l,step,minStep,shrink)>0 && shrink<=1 && angle>60 && angle<180)
            val tip=d/2/tan(Math.toRadians(angle/2))
            val end=-l-tip
            var last=0.0;var passes=0
            value("Point length",tip);value("Program Z (drill tip)",end)
            lines+=header(dialect,"DEEP DRILL")+listOf("T0707","M03 S800","G00 X0. Z3.")
            while(last>end+1e-9) {
                require(++passes<=2000)
                lines+="G00 Z${nc(last+0.5)}"
                last=max(last-step,end);step=max(minStep,step*shrink)
                lines+="G01 Z${nc(last)} F0.08";lines+="G00 Z3."
            }
            value("Pecks",passes.toDouble())
        }
    }
    return ToolResult(values,(lines+footer(clear,safe)).joinToString("\n"))
}
