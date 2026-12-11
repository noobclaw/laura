package com.laura.spindle

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.lazy.grid.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.text.NumberFormat

@Composable
fun ShelfPage(app: SpindleApp, shelf: Shelf, index: LibraryIndex, deck: Deck, all: Boolean,
              openAlbum: (List<Song>)->Unit, go: (String)->Unit) {
    val albums = remember(index) { index.albums.values.sortedBy { it.first().album.lowercase() } }
    val recent = remember(index) { albums.sortedByDescending { group -> group.maxOf { it.added } }.take(12) }
    LazyVerticalGrid(GridCells.Fixed(2),contentPadding=PaddingValues(16.dp),
        horizontalArrangement=Arrangement.spacedBy(12.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        if(!all) {
            item(span={ GridItemSpan(maxLineSpan) }) {
                val counts = remember(shelf) {
                    val bySource = shelf.songs.groupingBy { it.source }.eachCount()
                    shelf.sources.map { it.id to (bySource[it.id] ?: 0) }
                }
                Panel(Modifier.fillMaxWidth().clickable { go("sources") }) {
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Heading(tr(R.string.stack)); Spacer(Modifier.weight(1f)); Caption("SPINDLE STACK",true)
                    }
                    Spacer(Modifier.height(8.dp)); Rule()
                    Row(Modifier.fillMaxWidth().height(117.dp),verticalAlignment=Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(NumberFormat.getIntegerInstance().format(shelf.songs.size),fontSize=46.sp,
                                fontWeight=FontWeight.Black,letterSpacing=(-2).sp,lineHeight=49.sp)
                            Caption(tr(R.string.songs)+"  /  "+shelf.sources.size+" "+tr(R.string.sources))
                        }
                        StackDrawing(counts,deck.song.source,Modifier.weight(1f).fillMaxHeight())
                    }
                    Rule()
                    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(top=8.dp)) {
                        shelf.sources.forEachIndexed { i,source ->
                            if(i>0) Spacer(Modifier.padding(horizontal=10.dp).size(1.dp,32.dp).background(MaterialTheme.colorScheme.outlineVariant))
                            Column {
                                Row(verticalAlignment=Alignment.CenterVertically) {
                                    Text(if(source.id==deck.song.source) "▮ıı " else "• ",color=MaterialTheme.colorScheme.secondary,fontSize=13.sp)
                                    Text(sourceName(source),fontSize=13.sp,fontWeight=FontWeight.Bold,maxLines=1)
                                }
                                Caption(counts[i].second.toString(),true)
                            }
                        }
                    }
                }
            }
            item(span={GridItemSpan(maxLineSpan)}) {
                Column {
                    Row(Modifier.fillMaxWidth().padding(top=4.dp,bottom=10.dp),verticalAlignment=Alignment.CenterVertically) {
                        Heading(tr(R.string.recent)); Spacer(Modifier.weight(1f)); Caption(tr(R.string.by_date))
                    }
                    LazyRow(horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                        items(recent) { album ->
                            val song = album.first()
                            val shape = RoundedCornerShape(8.dp)
                            Row(Modifier.width(180.dp).clip(shape).border(1.dp,MaterialTheme.colorScheme.outlineVariant,shape)
                                .background(MaterialTheme.colorScheme.surface).clickable { app.transport.play(album,song) }.padding(6.dp),
                                verticalAlignment=Alignment.CenterVertically) {
                                Cover(song,app.library.artwork,Modifier.size(47.dp))
                                Column(Modifier.padding(start=8.dp)) {
                                    Text(song.title,maxLines=1,overflow=TextOverflow.Ellipsis,fontWeight=FontWeight.Bold,fontSize=15.sp)
                                    val source = shelf.sources.firstOrNull { it.id==song.source }
                                    Caption(source?.let { sourceName(it) }.orEmpty())
                                }
                            }
                        }
                    }
                }
            }
            item(span={GridItemSpan(maxLineSpan)}) {
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    Heading(tr(R.string.albums)); Spacer(Modifier.weight(1f))
                    TextButton(onClick={go("albums")}) { Text(tr(R.string.all_albums)+"  →") }
                }
            }
        }
        items(if(all) albums else recent,key={it.first().id}) { group ->
            val song = group.first()
            Column(Modifier.clickable { openAlbum(group) }) {
                Cover(song,app.library.artwork,Modifier.fillMaxWidth().aspectRatio(1f),peek=true)
                Text(song.album,Modifier.padding(top=5.dp),fontWeight=FontWeight.Bold,maxLines=1,overflow=TextOverflow.Ellipsis)
                Caption(song.albumArtist+" · "+group.size+" "+tr(R.string.songs))
            }
        }
    }
}

@Composable
fun MiniPlayer(app: SpindleApp, deck: Deck, open: ()->Unit) {
    Row(Modifier.fillMaxWidth().padding(horizontal=12.dp,vertical=7.dp).clip(RoundedCornerShape(15.dp))
        .background(Ink).clickable(onClick=open).padding(horizontal=10.dp,vertical=6.dp),verticalAlignment=Alignment.CenterVertically) {
        MiniDisc(deck.position,Modifier.size(46.dp))
        Column(Modifier.weight(1f).padding(horizontal=10.dp)) {
            Text(deck.song.title,color=Color.White,fontSize=16.sp,fontWeight=FontWeight.Bold,maxLines=1,overflow=TextOverflow.Ellipsis)
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text(deck.song.artist,Modifier.weight(1f),color=Paper,fontSize=11.sp,maxLines=1,overflow=TextOverflow.Ellipsis)
                Text(clockText(deck.position),color=Paper,fontSize=10.sp,fontFamily=FontFamily.Monospace)
            }
            val fraction = if(deck.duration>0) (deck.position.toFloat()/deck.duration).coerceIn(0f,1f) else 0f
            Box(Modifier.padding(top=3.dp).fillMaxWidth().height(3.dp).clip(CircleShape).background(Color.DarkGray)) {
                Spacer(Modifier.fillMaxWidth(fraction).fillMaxHeight().background(Signal))
            }
        }
        IconButton(onClick={ app.transport.command("toggle") },modifier=Modifier.size(48.dp)) {
            Box(Modifier.size(39.dp).background(Paper,CircleShape),contentAlignment=Alignment.Center) {
                Icon(if(deck.playing || deck.loading) Icons.Outlined.Pause else Icons.Outlined.PlayArrow,
                    tr(if(deck.playing || deck.loading) R.string.pause else R.string.play),tint=Ink)
            }
        }
    }
}

@Composable
fun SearchPage(app: SpindleApp,index: LibraryIndex, openAlbum: (List<Song>)->Unit, openArtist: (String)->Unit, go: (String)->Unit) {
    var text by rememberSaveable { mutableStateOf("") }
    val hits = remember(text,index) { index.search(text) }
    Column(Modifier.fillMaxSize().padding(horizontal=16.dp)) {
        OutlinedTextField(text,{text=it},Modifier.fillMaxWidth().padding(vertical=12.dp),singleLine=true,
            leadingIcon={Icon(Icons.Outlined.Search,null)},label={Text(tr(R.string.search_hint))})
        LazyColumn {
            if(hits.artists.isNotEmpty()) item { Heading(tr(R.string.artists)) }
            items(hits.artists) { name -> TextButton(onClick={openArtist(name)}) { Text(name) } }
            if(hits.albums.isNotEmpty()) item { Heading(tr(R.string.albums)) }
            items(hits.albums) { album -> TextButton(onClick={openAlbum(album)}) { Text(album.first().album+" · "+album.first().albumArtist) } }
            if(hits.songs.isNotEmpty()) item { Heading(tr(R.string.songs)) }
            items(hits.songs,key={it.id}) { song -> SongRow(app,song,hits.songs,go) }
            if(text.isNotBlank() && hits.songs.isEmpty() && hits.albums.isEmpty() && hits.artists.isEmpty())
                item { Caption(tr(R.string.no_results)) }
        }
    }
}

@Composable
fun PlaylistsPage(app: SpindleApp,shelf: Shelf,open: (String)->Unit,go: (String)->Unit) {
    var creating by remember { mutableStateOf(false) }
    var name by rememberSaveable { mutableStateOf("") }
    LazyColumn(contentPadding=PaddingValues(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
        item {
            Row(verticalAlignment=Alignment.CenterVertically) {
                Heading(tr(R.string.playlists)); Spacer(Modifier.weight(1f))
                Action(Icons.Outlined.Add,tr(R.string.new_list)) {
                    if(Limits.playlist(app.billing.state.value.pro,shelf.lists.size)) creating=true else go("paywall")
                }
            }
        }
        items(listOf(SongList(FAVORITES,FAVORITES,shelf.favorites))+shelf.lists) { list ->
            Panel(Modifier.fillMaxWidth().clickable { open(list.id) }) {
                Text(if(list.id==FAVORITES) tr(R.string.favorites) else list.name,fontWeight=FontWeight.Bold)
                Caption(list.songs.size.toString()+" "+tr(R.string.songs),true)
            }
        }
    }
    if(creating) AlertDialog(onDismissRequest={creating=false},title={Text(tr(R.string.new_list))},
        text={OutlinedTextField(name,{name=it},singleLine=true,label={Text(tr(R.string.name))})},
        confirmButton={TextButton(enabled=name.isNotBlank(),onClick={
            if(!app.library.createList(name)) go("paywall")
            name=""; creating=false
        }) {Text(tr(R.string.create))}},
        dismissButton={TextButton(onClick={creating=false}) {Text(tr(R.string.cancel))}})
}

@Composable
fun CollectionPage(app: SpindleApp,songs: List<Song>,go: (String)->Unit,listId: String?,back: ()->Unit) {
    val shelf by app.library.shelf.collectAsState()
    var confirm by remember { mutableStateOf(false) }
    LazyColumn(contentPadding=PaddingValues(16.dp)) {
        item {
            Row(verticalAlignment=Alignment.CenterVertically) {
                Button(enabled=songs.isNotEmpty(),onClick={app.transport.play(songs,songs.first())}) {
                    Icon(Icons.Outlined.PlayArrow,null); Text(tr(R.string.play))
                }
                Action(Icons.Outlined.Download,tr(R.string.download)) { if(!app.library.enqueue(songs)) go("paywall") }
                Spacer(Modifier.weight(1f))
                if(listId!=null && listId!=FAVORITES) Action(Icons.Outlined.Delete,tr(R.string.delete_item)) { confirm=true }
            }
        }
        items(songs,key={it.id}) { song -> SongRow(app,song,songs,go) }
        if(songs.isEmpty()) item { Caption(tr(R.string.empty)) }
    }
    if(confirm) AlertDialog(onDismissRequest={confirm=false},title={Text(tr(R.string.delete_item))},
        text={Text(shelf.lists.firstOrNull { it.id==listId }?.name.orEmpty())},
        confirmButton={TextButton(onClick={listId?.let(app.library::deleteList);confirm=false;back()}) {Text(tr(R.string.delete_item))}},
        dismissButton={TextButton(onClick={confirm=false}) {Text(tr(R.string.cancel))}})
}

@Composable
fun SongRow(app: SpindleApp,song: Song,queue: List<Song>,go: (String)->Unit) {
    var menu by remember(song.id) { mutableStateOf(false) }
    var lists by remember { mutableStateOf(false) }
    val downloaded by app.library.completed.collectAsState()
    val pending by app.library.pending.collectAsState()
    val shelf by app.library.shelf.collectAsState()
    Row(Modifier.fillMaxWidth().clickable { app.transport.play(queue,song) }.padding(vertical=5.dp),
        verticalAlignment=Alignment.CenterVertically) {
        Cover(song,app.library.artwork,Modifier.size(44.dp))
        Column(Modifier.weight(1f).padding(horizontal=10.dp)) {
            Text(song.title,fontWeight=FontWeight.SemiBold,maxLines=1,overflow=TextOverflow.Ellipsis)
            Caption(song.artist+" · "+song.album)
        }
        if(song.id in downloaded) Icon(Icons.Outlined.OfflinePin,tr(R.string.downloaded),Modifier.size(16.dp))
        else if(song.id in pending) CircularProgressIndicator(Modifier.size(16.dp),strokeWidth=2.dp)
        Box {
            Action(Icons.Outlined.MoreVert,tr(R.string.more)) { menu=true }
            DropdownMenu(menu,{menu=false}) {
                DropdownMenuItem(text={Text(tr(R.string.favorites)+(if(song.id in shelf.favorites) " ✓" else ""))},
                    onClick={app.library.toggleInList(FAVORITES,song);menu=false})
                DropdownMenuItem(text={Text(tr(R.string.add_to_list))},onClick={menu=false;lists=true})
                DropdownMenuItem(text={Text(tr(if(song.id in downloaded) R.string.remove_download else R.string.download))},onClick={
                    menu=false
                    if(song.id in downloaded) app.library.removeDownloads(setOf(song.id)) else if(!app.library.enqueue(listOf(song))) go("paywall")
                })
            }
        }
    }
    Rule()
    if(lists) AlertDialog(onDismissRequest={lists=false},title={Text(tr(R.string.add_to_list))},text={
        Column(Modifier.verticalScroll(rememberScrollState())) {
            if(shelf.lists.isEmpty()) TextButton(onClick={lists=false;go("lists")}) {Text(tr(R.string.new_list))}
            shelf.lists.forEach { list ->
                TextButton(onClick={app.library.toggleInList(list.id,song);lists=false}) {
                    Text(list.name+(if(song.id in list.songs) " ✓" else ""))
                }
            }
        }
    },confirmButton={TextButton(onClick={lists=false}) {Text(tr(R.string.done))}})
}
