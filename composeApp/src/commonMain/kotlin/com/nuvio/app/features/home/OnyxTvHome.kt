package com.nuvio.app.features.home

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil3.compose.AsyncImage
import coil3.compose.LocalPlatformContext
import coil3.request.ImageRequest
import com.nuvio.app.core.ui.onyxTvFocusRing
import com.nuvio.app.features.watchprogress.ContinueWatchingItem

/** Native 10-foot home presentation. The repository, navigation and play actions remain shared. */
@Composable
internal fun OnyxTvHome(
    heroItems: List<MetaPreview>,
    sections: List<HomeCatalogSection>,
    continueItems: List<ContinueWatchingItem>,
    upcoming: List<ContinueWatchingItem>,
    loading: Boolean,
    listState: LazyListState,
    onPosterClick: ((MetaPreview) -> Unit)?,
    onPosterLongClick: ((MetaPreview) -> Unit)?,
    onContinueClick: ((ContinueWatchingItem) -> Unit)?,
    onContinueLongClick: ((ContinueWatchingItem) -> Unit)?,
    onCatalogClick: ((HomeCatalogSection) -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val black = Color(0xff08090c)
    var filter by remember { mutableStateOf("all") }
    val matches: (String) -> Boolean = { type -> filter == "all" || type.equals(filter, ignoreCase = true) }
    val featured = remember(heroItems, sections, filter) {
        (heroItems.filter { matches(it.type) }.ifEmpty {
            sections.flatMap { it.items }.filter { matches(it.type) }
        }).distinctBy { it.stableKey() }.take(8)
    }
    var featuredIndex by remember(filter) { mutableIntStateOf(0) }
    val hero = featured.getOrNull(featuredIndex.coerceIn(0, (featured.size - 1).coerceAtLeast(0)))
    BoxWithConstraints(modifier.fillMaxSize().background(black)) {
        val heroHeight = (maxHeight * 0.64f).coerceIn(234.dp, 450.dp)
        LazyColumn(state = listState, contentPadding = PaddingValues(bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)) {
            item("hero") {
                Box(Modifier.fillMaxWidth().height(heroHeight)) {
                    if (hero != null) {
                        TvArtwork(hero.heroBackdropUrl ?: hero.banner ?: hero.landscapePoster ?: hero.poster,
                            Modifier.align(Alignment.CenterEnd).fillMaxWidth(0.82f).fillMaxHeight(), 1280, 720)
                        Box(Modifier.fillMaxSize().background(Brush.horizontalGradient(
                            0f to black, 0.18f to black.copy(alpha = 0.98f),
                            0.48f to black.copy(alpha = 0.72f), 1f to Color.Transparent)))
                        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(
                            0f to black.copy(alpha = 0.25f), 0.55f to Color.Transparent,
                            1f to black)))
                    }
                    Column(Modifier.align(Alignment.TopStart).padding(start = 24.dp, top = 18.dp)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            listOf("all" to "For you", "movie" to "Movies", "series" to "TV shows").forEach { (key, label) ->
                                TvAction(label, filter == key, Modifier) { filter = key }
                            }
                        }
                    }
                    Column(Modifier.align(Alignment.BottomStart).fillMaxWidth(0.58f)
                        .padding(start = 24.dp, bottom = 14.dp, end = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(if (hero != null) "FEATURED" else "ONYX TV", color = Color(0xffee5267),
                            style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                        Text(hero?.name ?: if (loading) "Loading your library…" else "Your entertainment",
                            color = Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis,
                            style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold)
                        if (hero != null) {
                            Text(listOfNotNull(hero.releaseInfo, hero.ageRating, hero.runtime,
                                hero.genres.take(3).joinToString(" · ").takeIf { it.isNotBlank() }).joinToString("  •  "),
                                color = Color(0xffc8c8cf), maxLines = 1, overflow = TextOverflow.Ellipsis,
                                style = MaterialTheme.typography.bodyMedium)
                            hero.description?.takeIf { it.isNotBlank() }?.let {
                                Text(it, color = Color(0xffd0d0d7), maxLines = 2,
                                    overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodyMedium)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                TvAction("More info", true, Modifier) { onPosterClick?.invoke(hero) }
                                if (featured.size > 1) TvAction("Next featured", false, Modifier) {
                                    featuredIndex = (featuredIndex + 1) % featured.size
                                }
                            }
                        } else Text(if (loading) "Getting your catalog ready" else "Sign in or configure sources under Settings.",
                            color = Color(0xffb0b1ba), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
            val resumes = continueItems.filter { matches(it.parentMetaType) }
            if (resumes.isNotEmpty()) item("continue") {
                TvContinueShelf("Continue watching", resumes, onContinueClick, onContinueLongClick)
            }
            if (upcoming.any { matches(it.parentMetaType) }) item("upcoming") {
                TvContinueShelf("Coming up", upcoming.filter { matches(it.parentMetaType) }, onContinueClick, onContinueLongClick)
            }
            if (featured.isNotEmpty()) item("featured") {
                TvPosterShelf("Featured", featured, onPosterClick, onPosterLongClick)
            }
            sections.distinctBy { it.key }.forEach { section ->
                val visible = section.items.filter { matches(it.type) }.distinctBy { it.stableKey() }.take(18)
                if (visible.isNotEmpty()) item("section:" + section.key) {
                    TvPosterShelf(section.title, visible, onPosterClick, onPosterLongClick,
                        if (section.canOpenCatalog(18)) onCatalogClick?.let { { it(section) } } else null)
                }
            }
        }
    }
}

@Composable
private fun TvArtwork(url: String?, modifier: Modifier, width: Int, height: Int) {
    val ctx = LocalPlatformContext.current
    val model = remember(url, width, height, ctx) {
        ImageRequest.Builder(ctx).data(url).size(width, height).build()
    }
    AsyncImage(model, contentDescription = null, modifier = modifier, contentScale = ContentScale.Crop)
}

@Composable
private fun TvAction(label: String, prominent: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val shape = RoundedCornerShape(5.dp)
    Box(modifier.onyxTvFocusRing(5.dp).clip(shape)
        .background(if (prominent) Color(0xffeeeeef) else Color(0xff25262b))
        .clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 9.dp)) {
        Text(label, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.labelLarge,
            color = if (prominent) Color(0xff151519) else Color.White)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun TvPosterShelf(title: String, items: List<MetaPreview>, onClick: ((MetaPreview) -> Unit)?,
    onLongClick: ((MetaPreview) -> Unit)?, onViewAll: (() -> Unit)? = null) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 24.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(title, Modifier.weight(1f), color = Color.White, fontWeight = FontWeight.Bold,
                style = MaterialTheme.typography.titleLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (onViewAll != null) TvAction("View all", false, Modifier, onViewAll)
        }
        LazyRow(contentPadding = PaddingValues(horizontal = 24.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            items(items, key = { it.stableKey() }) { entry ->
                Column(Modifier.width(152.dp).onyxTvFocusRing(6.dp)
                    .clip(RoundedCornerShape(6.dp)).background(Color(0xff17191e))
                    .combinedClickable(onClick = { onClick?.invoke(entry) },
                        onLongClick = onLongClick?.let { { it(entry) } })) {
                    TvArtwork(entry.heroBackdropUrl ?: entry.landscapePoster ?: entry.banner ?: entry.poster,
                        Modifier.fillMaxWidth().height(86.dp), 384, 216)
                    Text(entry.name, Modifier.padding(horizontal = 8.dp, vertical = 8.dp), color = Color.White,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodyMedium)
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun TvContinueShelf(title: String, items: List<ContinueWatchingItem>,
    onClick: ((ContinueWatchingItem) -> Unit)?, onLongClick: ((ContinueWatchingItem) -> Unit)?) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(title, Modifier.padding(horizontal = 24.dp), color = Color.White, fontWeight = FontWeight.Bold,
            style = MaterialTheme.typography.titleLarge)
        LazyRow(contentPadding = PaddingValues(horizontal = 24.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            items(items.distinctBy { it.videoId }, key = { it.videoId }) { entry ->
                Column(Modifier.width(190.dp).onyxTvFocusRing(6.dp).clip(RoundedCornerShape(6.dp))
                    .background(Color(0xff17191e)).combinedClickable(onClick = { onClick?.invoke(entry) },
                        onLongClick = onLongClick?.let { { it(entry) } })) {
                    TvArtwork(entry.episodeThumbnail ?: entry.background ?: entry.imageUrl ?: entry.poster,
                        Modifier.fillMaxWidth().height(106.dp), 480, 270)
                    if (entry.progressFraction > 0f) Box(Modifier.fillMaxWidth().height(3.dp).background(Color(0xff56575c))) {
                        Box(Modifier.fillMaxWidth(entry.progressFraction.coerceIn(0f, 1f)).fillMaxHeight().background(Color(0xffe94056)))
                    }
                    Text(entry.title, Modifier.padding(start = 8.dp, end = 8.dp, top = 6.dp),
                        color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                    Text(entry.subtitle.ifBlank { "Resume" }, Modifier.padding(start = 8.dp, end = 8.dp, bottom = 8.dp),
                        color = Color(0xffbcbcc4), maxLines = 1, overflow = TextOverflow.Ellipsis,
                        style = MaterialTheme.typography.labelSmall)
                }
            }
        }
    }
}
