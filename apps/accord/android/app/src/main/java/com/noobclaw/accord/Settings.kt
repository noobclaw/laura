package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import java.util.Locale

@Composable fun Settings(lab: Notebook, pro: Boolean, lock: Boolean, toggleLock: () -> Unit, review: () -> Unit, go: (String) -> Unit) {
    val book=lab.book
    var rate by rememberSaveable { mutableStateOf(book.drops.toString()) }
    Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(9.dp)) {
        Picker(tr("App language"),languageNames,languageCodes.indexOf(book.language.ifEmpty {Locale.getDefault().language})) {
            lab.save(book.copy(language=languageCodes[it]))
        }
        SettingsRow(tr("Privacy policy"),{go("Privacy policy")})
        Rule()
        Field(tr("Drops per gram"),rate,{rate=it},true)
        TextButton(enabled=number(rate)?.let {it>0 && it!=book.drops}==true,onClick={number(rate)?.let { lab.save(book.copy(drops=it)) }}) {Text(tr("Apply"))}
        Heading(tr("Look"))
        Choice(listOf("Atelier","Noir  ·  Pro"),if(pro && book.noir) 1 else 0,{ i ->
            if(i==1 && !pro) go("Shop") else lab.save(book.copy(noir=i==1))
        })
        SettingsRow(tr("App Lock")+"   "+(if(lock) "●" else "○"),{if(pro || lock) toggleLock() else go("Shop")})
        SettingsRow("Accord Pro   ·   "+tr("Restore purchases"),{go("Shop")})
        SettingsRow(tr("Rate Accord"),review)
        Rule()
        Small(tr("Accord compares against the limits you enter. It is not a regulatory assessment."))
        Small(tr("Not an IFRA safety assessment"))
    }
}
@Composable private fun SettingsRow(label: String, click: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick=click).padding(vertical=11.dp),verticalAlignment=Alignment.CenterVertically) {
        Text(label,Modifier.weight(1f));Text("→")
    }
}
@Composable fun Privacy() {
    Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=20.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
        Folio("ACCORD   /   PRIVACY")
        Heading(tr("Offline atelier"))
        Text(tr("Your formulas, materials and journal are stored on this device. You choose when to export a file."))
        Text(tr("Accord has no account, analytics or advertising. Google Play handles purchases and reviews."))
        Small("https://256btc.com/privacy/accord/")
    }
}
