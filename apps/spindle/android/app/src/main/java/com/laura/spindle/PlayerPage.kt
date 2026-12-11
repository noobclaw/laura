package com.laura.spindle

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
fun PlayerPage(app: SpindleApp,deck: Deck,go: (String)->Unit) {
    val transport = app.transport
    val shelf by app.library.shelf.collectAsState()
    val tracks = remember(shelf.songs) { shelf.songs.associateBy { it.id } }
    var sleep by remember { mutableStateOf(false) }
    var dragging by remember(deck.song.id) { mutableStateOf<Float?>(null) }
    val fraction = if(deck.duration>0) (deck.position.toFloat()/deck.duration).coerceIn(0f,1f) else 0f
    LazyColumn(contentPadding=PaddingValues(16.dp),horizontalAlignment=Alignment.CenterHorizontally) {
        item {
            Column(horizontalAlignment=Alignment.CenterHorizontally) {
                PlayerPlatter(Modifier.fillMaxWidth().aspectRatio(1.12f),deck.position,fraction)
                Spacer(Modifier.height(14.dp))
                Heading(deck.song.title)
                Caption(deck.song.artist+" · "+deck.song.album)
                Slider(value=dragging ?: fraction,onValueChange={dragging=it},onValueChangeFinished={
                    dragging?.let {transport.command("seek",(it*deck.duration).toInt())};dragging=null
                },enabled=deck.duration>0,modifier=Modifier.fillMaxWidth())
                Row { Caption(clockText(((dragging ?: fraction)*deck.duration).toInt()),true)
                    Spacer(Modifier.weight(1f));Caption(clockText(deck.duration),true) }
                Row(Modifier.fillMaxWidth().padding(vertical=9.dp),horizontalArrangement=Arrangement.SpaceEvenly,
                    verticalAlignment=Alignment.CenterVertically) {
                    val mode=when(deck.order) {Order.LIST->R.string.repeat_mode;Order.SHUFFLE->R.string.shuffle;Order.ONE->R.string.repeat_one}
                    Action(when(deck.order) {Order.LIST->Icons.Outlined.Repeat;Order.SHUFFLE->Icons.Outlined.Shuffle;Order.ONE->Icons.Outlined.RepeatOne},
                        tr(mode)) {transport.command("order")}
                    Action(Icons.Outlined.SkipPrevious,tr(R.string.previous)) {transport.command("previous")}
                    FilledIconButton(onClick={transport.command("toggle")},modifier=Modifier.size(58.dp)) {
                        Icon(if(deck.playing || deck.loading) Icons.Outlined.Pause else Icons.Outlined.PlayArrow,
                            tr(if(deck.playing || deck.loading) R.string.pause else R.string.play),Modifier.size(30.dp))
                    }
                    Action(Icons.Outlined.SkipNext,tr(R.string.next)) {transport.command("next")}
                    Action(Icons.Outlined.Timer,tr(R.string.sleep)) {
                        if(app.billing.state.value.pro) sleep=true else go("paywall")
                    }
                }
                if(deck.timer!=0) Caption(tr(R.string.sleep)+" · "+if(deck.timer==-1) tr(R.string.end_song) else "${deck.timer} min")
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    Heading(tr(R.string.queue));Spacer(Modifier.weight(1f))
                    Action(if(deck.song.id in shelf.favorites) Icons.Outlined.Favorite else Icons.Outlined.FavoriteBorder,
                        tr(R.string.favorites)) {app.library.toggleInList(FAVORITES,deck.song)}
                }
            }
        }
        val ids = deck.queue.ifEmpty { shelf.songs.map { it.id } }
        itemsIndexed(ids,key={_,id->id}) { i,id ->
            tracks[id]?.let { song ->
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    Column(Modifier.weight(1f).clickable {transport.play(ids.mapNotNull(tracks::get),song)}.padding(vertical=8.dp)) {
                        Text(song.title,fontWeight=if(id==deck.song.id) FontWeight.Black else FontWeight.Normal)
                        Caption(song.artist)
                    }
                    if(i>0) Action(Icons.Outlined.KeyboardArrowUp,tr(R.string.move_up)) {transport.move(i,-1)}
                    if(i<ids.lastIndex) Action(Icons.Outlined.KeyboardArrowDown,tr(R.string.move_down)) {transport.move(i,1)}
                }
                Rule()
            }
        }
    }
    if(sleep) AlertDialog(onDismissRequest={sleep=false},title={Text(tr(R.string.sleep))},text={
        Column { listOf(15,30,45,60,-1,0).forEach { minutes ->
            TextButton(onClick={transport.command("sleep",minutes);sleep=false}) {
                Text(when(minutes) {-1->tr(R.string.end_song);0->tr(R.string.off);else->"$minutes min"})
            }
        } }
    },confirmButton={TextButton(onClick={sleep=false}) {Text(tr(R.string.close))}})
}
