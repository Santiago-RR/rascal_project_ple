package objectilang.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.*

@Serializable
data class RunResult(
    val success: Boolean = false,
    val module: String = "",
    val parseOk: Boolean = false,
    val typeCheckOk: Boolean = false,
    val semanticOk: Boolean = false,
    val typeErrors: List<String> = emptyList(),
    val semanticErrors: List<String> = emptyList(),
    val output: List<String> = emptyList(),
    val error: String = "",
    val codigoFormateado: String = "",
    val resumen: String = "",
    val ast: JsonObject? = null
)

data class GenericParamInfo(val variance: String, val name: String) {
    fun format(): String = "$variance$name"
}

data class ParamInfo(val mode: String, val name: String, val typeName: String) {
    fun format(): String = "${if (mode.isNotBlank()) "$mode " else ""}$name: $typeName"
}

data class MethodInfo(
    val owner: String?,
    val name: String,
    val isOverride: Boolean,
    val params: List<ParamInfo>,
    val returnType: String?
) {
    fun signature(): String {
        val prefix = buildString {
            if (isOverride) append("override ")
            if (!owner.isNullOrBlank()) append("$owner.")
        }
        val ret = returnType?.let { ": $it" } ?: ""
        return "$prefix$name(${params.joinToString(", ") { it.format() }})$ret"
    }
}

data class ObjectModuleInfo(
    val name: String,
    val genericParams: List<GenericParamInfo>,
    val parent: String?,
    val constructorParams: List<ParamInfo>,
    val fields: List<ParamInfo>,
    val methods: List<MethodInfo>
)

object ObjectilangAstReader {

    fun formatType(typeObj: JsonObject?): String {
        if (typeObj == null) return "Unit"
        return when (typeObj["type"]?.jsonPrimitive?.contentOrNull) {
            "primitive" -> typeObj["prim"]?.jsonPrimitive?.contentOrNull ?: "?"
            "userType" -> {
                val base = typeObj["name"]?.jsonPrimitive?.contentOrNull ?: "?"
                val args = typeObj["args"]?.jsonArray?.mapNotNull {
                    (it as? JsonObject)?.let { argObj -> formatType(argObj) }
                }.orEmpty()
                if (args.isEmpty()) base else "$base[${args.joinToString(", ")}]"
            }
            else -> "?"
        }
    }

    fun extractObjects(ast: JsonObject?): List<ObjectModuleInfo> {
        if (ast == null) return emptyList()
        val allDefs = (ast["defs"]?.jsonArray.orEmpty() + ast["otherDefs"]?.jsonArray.orEmpty())
        val objects = mutableListOf<ObjectModuleInfo>()

        for (defEl in allDefs) {
            val defObj = defEl as? JsonObject ?: continue
            if (defObj["type"]?.jsonPrimitive?.contentOrNull != "objectDef") continue
            val obj = defObj["object"] as? JsonObject ?: continue

            val name = obj["name"]?.jsonPrimitive?.contentOrNull ?: continue
            val generics = obj["params"]?.jsonArray.orEmpty().mapNotNull { gpEl ->
                val gp = gpEl as? JsonObject ?: return@mapNotNull null
                GenericParamInfo(
                    variance = gp["variance"]?.jsonPrimitive?.contentOrNull ?: "",
                    name = gp["name"]?.jsonPrimitive?.contentOrNull ?: ""
                )
            }
            val parentObj = obj["parent"] as? JsonObject
            val parent = parentObj?.get("superType")?.jsonPrimitive?.contentOrNull

            val ctor = obj["constructor"]?.jsonArray.orEmpty().mapNotNull { pEl ->
                val p = pEl as? JsonObject ?: return@mapNotNull null
                ParamInfo(
                    mode = p["mode"]?.jsonPrimitive?.contentOrNull ?: "",
                    name = p["name"]?.jsonPrimitive?.contentOrNull ?: "",
                    typeName = formatType(p["paramType"] as? JsonObject)
                )
            }

            val fields = mutableListOf<ParamInfo>()
            val methods = mutableListOf<MethodInfo>()

            for (mEl in obj["body"]?.jsonArray.orEmpty()) {
                val member = mEl as? JsonObject ?: continue
                when (member["type"]?.jsonPrimitive?.contentOrNull) {
                    "field" -> {
                        val decl = member["field"] as? JsonObject ?: continue
                        fields += ParamInfo(
                            mode = decl["mode"]?.jsonPrimitive?.contentOrNull ?: "val",
                            name = decl["name"]?.jsonPrimitive?.contentOrNull ?: "",
                            typeName = formatType(decl["declaredType"] as? JsonObject)
                        )
                    }
                    "method" -> {
                        val mObj = member["method"] as? JsonObject ?: continue
                        parseMethod(mObj)?.let { methods += it }
                    }
                }
            }

            objects += ObjectModuleInfo(name, generics, parent, ctor, fields, methods)
        }
        return objects
    }

    fun extractTopLevelMethods(ast: JsonObject?): List<MethodInfo> {
        if (ast == null) return emptyList()
        val allDefs = (ast["defs"]?.jsonArray.orEmpty() + ast["otherDefs"]?.jsonArray.orEmpty())
        val methods = mutableListOf<MethodInfo>()

        for (defEl in allDefs) {
            val defObj = defEl as? JsonObject ?: continue
            if (defObj["type"]?.jsonPrimitive?.contentOrNull == "methodDef") {
                val mObj = defObj["method"] as? JsonObject ?: continue
                parseMethod(mObj)?.let { methods += it }
            }
        }
        if (ast["main"] is JsonObject) {
            methods += MethodInfo(owner = null, name = "main", isOverride = false, params = emptyList(), returnType = "Unit")
        }
        return methods
    }

    private fun parseMethod(mObj: JsonObject): MethodInfo? {
        val name = mObj["name"]?.jsonPrimitive?.contentOrNull ?: return null
        val owner = mObj["owner"]?.jsonPrimitive?.contentOrNull
        val isOverride = mObj["override"]?.jsonPrimitive?.booleanOrNull ?: false
        val params = mObj["params"]?.jsonArray.orEmpty().mapNotNull { pEl ->
            val p = pEl as? JsonObject ?: return@mapNotNull null
            ParamInfo(
                mode = "",
                name = p["name"]?.jsonPrimitive?.contentOrNull ?: "",
                typeName = formatType(p["paramType"] as? JsonObject)
            )
        }
        val retType = (mObj["returnType"] as? JsonObject)?.let { formatType(it) }
        return MethodInfo(owner, name, isOverride, params, retType)
    }
}