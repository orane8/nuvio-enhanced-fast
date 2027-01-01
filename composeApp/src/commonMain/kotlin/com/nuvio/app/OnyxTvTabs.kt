package com.nuvio.app

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Tv
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.nuvio.app.core.ui.LocalNuvioBottomNavigationOverlayPadding
import com.nuvio.app.core.ui.LocalNuvioTabletNavLayout
import com.nuvio.app.core.ui.onyxTvFocusRing

private data class TvTab(val tab: AppScreenTab, val label: String, val icon: ImageVector)

@Composable
internal fun OnyxTvTabs(
    selectedTab: AppScreenTab,
    showLiveTv: Boolean,
    requests: AppTabRequests,
    state: AppTabState,
    actions: AppTabActions,
    ready: Boolean,
    onTabSelected: (AppScreenTab) -> Unit,
) {
    val tabs = remember(showLiveTv) {
        buildList {
            add(TvTab(AppScreenTab.Home, "Home", Icons.Filled.Home))
            add(TvTab(AppScreenTab.Search, "Search", Icons.Filled.Search))
            add(TvTab(AppScreenTab.Library, "Library", Icons.Filled.Favorite))
            if (showLiveTv) add(TvTab(AppScreenTab.LiveTv, "Live TV", Icons.Filled.Tv))
            add(TvTab(AppScreenTab.Settings, "Settings", Icons.Filled.Settings))
        }
    }
    val firstFocus = remember { FocusRequester() }
    LaunchedEffect(ready) {
        if (ready) runCatching { firstFocus.requestFocus() }
    }
    Row(
        Modifier.fillMaxSize().background(Color(0xff09090d))
            .padding(start = 10.dp, top = 10.dp, bottom = 10.dp)
            .alpha(if (ready) 1f else 0f),
    ) {
        Column(
            Modifier.width(82.dp).fillMaxHeight().padding(end = 8.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text("ONYX", color = Color.White, fontWeight = FontWeight.ExtraBold,
                style = MaterialTheme.typography.titleMedium)
            Text("TV", color = Color(0xffeb3654), style = MaterialTheme.typography.labelLarge)
            Spacer(Modifier.height(14.dp))
            tabs.forEachIndexed { index, entry ->
                val selected = entry.tab == selectedTab
                Column(
                    Modifier.fillMaxWidth().height(58.dp)
                        .then(if (index == 0) Modifier.focusRequester(firstFocus) else Modifier)
                        .onyxTvFocusRing()
                        .background(if (selected) Color(0xff30202a) else Color.Transparent, RoundedCornerShape(10.dp))
                        .clickable(enabled = ready) { onTabSelected(entry.tab) }
                        .padding(horizontal = 10.dp),
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Icon(entry.icon, contentDescription = null, tint = if (selected) Color.White else Color(0xffaaa8ad))
                    Text(entry.label, color = if (selected) Color.White else Color(0xffaaa8ad),
                        style = MaterialTheme.typography.labelSmall, maxLines = 1)
                }
            }
        }
        CompositionLocalProvider(
            LocalNuvioBottomNavigationOverlayPadding provides 0.dp,
            LocalNuvioTabletNavLayout provides false,
        ) {
            AppTabHost(
                selectedTab = selectedTab,
                requests = requests,
                state = state,
                actions = actions,
                modifier = Modifier.weight(1f).fillMaxHeight(),
            )
        }
    }
}
