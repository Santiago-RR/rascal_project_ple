package objectilang.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import objectilang.model.ObjectilangAstReader
import objectilang.model.RunResult
import objectilang.service.LangService
import java.io.File
import javax.swing.JFileChooser
import javax.swing.filechooser.FileNameExtensionFilter

@Composable
fun MainWindow() {
    val service = remember { LangService() }
    val scope   = rememberCoroutineScope()

    var filePath by remember { mutableStateOf("") }
    var result   by remember { mutableStateOf<RunResult?>(null) }
    var running  by remember { mutableStateOf(false) }

    val green   = Color(0xFF2E7D32)
    val red     = Color(0xFFC62828)
    val yellow  = Color(0xFFF57F17)
    val blue    = Color(0xFF90CAF9)
    val bg      = Color(0xFF1E1E1E)
    val surface = Color(0xFF2D2D2D)
    val text    = Color(0xFFEEEEEE)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(bg)
            .padding(24.dp)
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Text("Objectilang — Runner", color = text, fontSize = 22.sp, fontWeight = FontWeight.Bold)

        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            OutlinedTextField(
                value = filePath,
                onValueChange = { filePath = it },
                label = { Text("Ruta del archivo .ol", color = Color.Gray) },
                modifier = Modifier.weight(1f),
                singleLine = true,
                colors = OutlinedTextFieldDefaults.colors(
                    focusedTextColor = text, unfocusedTextColor = text,
                    focusedBorderColor = blue, unfocusedBorderColor = Color.Gray
                ),
                textStyle = LocalTextStyle.current.copy(fontFamily = FontFamily.Monospace)
            )

            Button(
                onClick = {
                    val chooser = JFileChooser().apply {
                        fileFilter = FileNameExtensionFilter("Archivos Objectilang (*.ol)", "ol")
                        currentDirectory = File(System.getProperty("user.dir")).parentFile
                            ?: File(System.getProperty("user.home"))
                    }
                    if (chooser.showOpenDialog(null) == JFileChooser.APPROVE_OPTION)
                        filePath = chooser.selectedFile.absolutePath
                },
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF455A64))
            ) {
                Text("Buscar")
            }

            Button(
                onClick = {
                    scope.launch {
                        running = true
                        result  = service.run(filePath.trim())
                        running = false
                    }
                },
                enabled = filePath.isNotBlank() && !running,
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF1565C0))
            ) {
                if (running)
                    CircularProgressIndicator(modifier = Modifier.size(18.dp), color = text, strokeWidth = 2.dp)
                else
                    Text("Correr")
            }
        }

        result?.let { r ->
            val objects = remember(r.ast) { ObjectilangAstReader.extractObjects(r.ast) }
            val topMethods = remember(r.ast) { ObjectilangAstReader.extractTopLevelMethods(r.ast) }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(surface, RoundedCornerShape(8.dp))
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    StatusChip("Parse", r.parseOk, green, red)
                    StatusChip("Tipos (Expr)", r.typeCheckOk, green, yellow)
                    StatusChip("Objetos (Punto 6)", r.semanticOk, green, red)
                    if (r.module.isNotBlank())
                        Text("archivo: ${r.module}", color = blue, fontFamily = FontFamily.Monospace, fontSize = 13.sp)
                }

                if (r.resumen.isNotBlank()) {
                    Text(r.resumen, color = Color(0xFFB0BEC5), fontFamily = FontFamily.Monospace, fontSize = 12.sp)
                }

                if (r.error.isNotBlank()) {
                    SectionBox("Error de Rascal", r.error, red)
                }

                if (r.semanticErrors.isNotEmpty()) {
                    SectionBox("Errores de tipos en objetos / existencia", r.semanticErrors.joinToString("\n"), red)
                }

                if (r.typeErrors.isNotEmpty()) {
                    SectionBox("Errores de tipos en expresiones", r.typeErrors.joinToString("\n"), yellow)
                }

                if (objects.isNotEmpty() || topMethods.isNotEmpty()) {
                    val modulesText = buildString {
                        objects.forEach { obj ->
                            val gens = if (obj.genericParams.isEmpty()) ""
                                       else "[${obj.genericParams.joinToString(", ") { it.format() }}]"
                            val ext = obj.parent?.let { " extends $it" } ?: ""
                            val ctor = if (obj.constructorParams.isEmpty()) ""
                                       else "(${obj.constructorParams.joinToString(", ") { it.format() }})"
                            appendLine("object ${obj.name}$gens$ext$ctor")
                            obj.fields.forEach { f -> appendLine("    campo: ${f.format()}") }
                            obj.methods.forEach { m -> appendLine("    metodo: ${m.signature()}") }
                        }
                        if (topMethods.isNotEmpty()) {
                            if (objects.isNotEmpty()) appendLine()
                            topMethods.forEach { m -> appendLine("method ${m.signature()}") }
                        }
                    }.trimEnd()

                    SectionBox("Módulos definidos en el archivo (Objetos y Métodos)", modulesText, blue)
                }

                if (r.output.isNotEmpty()) {
                    SectionBox("Output", r.output.joinToString("\n"), green)
                }
            }
        }
    }
}

@Composable
private fun StatusChip(label: String, ok: Boolean, okColor: Color, failColor: Color) {
    val color = if (ok) okColor else failColor
    Box(
        modifier = Modifier
            .background(color.copy(alpha = 0.2f), RoundedCornerShape(4.dp))
            .padding(horizontal = 10.dp, vertical = 4.dp)
    ) {
        Text("$label: ${if (ok) "OK" else "FAIL"}", color = color, fontSize = 12.sp, fontWeight = FontWeight.Medium)
    }
}

@Composable
private fun SectionBox(title: String, content: String, color: Color) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, color = color, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(color.copy(alpha = 0.08f), RoundedCornerShape(4.dp))
                .padding(10.dp)
                .heightIn(max = 220.dp)
                .verticalScroll(rememberScrollState())
        ) {
            Text(content, color = Color(0xFFEEEEEE), fontFamily = FontFamily.Monospace, fontSize = 13.sp)
        }
    }
}