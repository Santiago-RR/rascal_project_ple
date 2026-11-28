module RunnerJson

import IO;
import Set;
import List;
import String;
import ParseTree;
import Exception;
import Message;

import Lexical;
import SyntaxObjects;
import SyntaxExpr;
import AST;
import Implode;
extend Checker;
extend CheckerB;
import Eval;
import Json;
import analysis::typepal::TypePal;

str esc(str s) =
    replaceAll(replaceAll(replaceAll(replaceAll(replaceAll(
        s, "\\", "\\\\"), "\"", "\\\""), "\n", "\\n"), "\r", "\\r"), "\t", "\\t");

str jsonArr(list[str] items) =
    "[<intercalate(", ", [ "\"<esc(i)>\"" | i <- items ])>]";

str jsonRawArr(list[str] rawItems) =
    "[<intercalate(", ", rawItems)>]";

str jsonObj(list[tuple[str k, str v]] fields) =
    "{" + intercalate(", ", ["\"<esc(k)>\": <v>" | <k, v> <- fields]) + "}";

str jsonResult(
    bool success,
    str modName,
    bool parseOk,
    bool tcOk,
    bool semOk,
    list[str] tcErrs,
    list[str] semErrs,
    list[str] output,
    str err,
    str codigoFormateado,
    str resumen,
    str astJson
) =
    "{\"success\":<success>,"
    + "\"module\":\"<esc(modName)>\","
    + "\"parseOk\":<parseOk>,"
    + "\"typeCheckOk\":<tcOk>,"
    + "\"semanticOk\":<semOk>,"
    + "\"typeErrors\":<jsonArr(tcErrs)>,"
    + "\"semanticErrors\":<jsonArr(semErrs)>,"
    + "\"output\":<jsonArr(output)>,"
    + "\"error\":\"<esc(err)>\","
    + "\"codigoFormateado\":\"<esc(codigoFormateado)>\","
    + "\"resumen\":\"<esc(resumen)>\","
    + "\"ast\":<astJson>}";

// Resuelve rutas absolutas (Windows/Unix), relativas o nombres cortos en examples/
loc resolveInputFile(str rawPath) {
    str norm = replaceAll(trim(rawPath), "\\", "/");
    if (startsWith(norm, "/")) return |file:///| + substring(norm, 1);
    if (contains(norm, ":")) return |file:///| + norm;
    loc direct = |cwd:///| + norm;
    if (exists(direct)) return direct;
    loc inExamples = |cwd:///examples| + norm;
    if (exists(inExamples)) return inExamples;
    loc withExt = |cwd:///examples| + "<norm>.ol";
    if (exists(withExt)) return withExt;
    return direct;
}

bool isObjectSemanticError(str msg) =
    contains(msg, "Undefined class")
    || contains(msg, "heredar de sí mismo")
    || contains(msg, "Undefined type");

// Punto de entrada invocado por LangService.kt (parámetro posicional obligatorio)
public void main(list[str] args) {
    str src;
    str modName = "snippet1.ol";
    try {
        loc file = isEmpty(args)
            ? |cwd:///examples/snippet1.ol|
            : resolveInputFile(args[0]);
        modName = file.file;
        src = readFile(file);
    } catch value e: {
        println(jsonResult(false, modName, false, false, false, [], [], [], "No se pudo leer el archivo: <e>", "", "", "null"));
        return;
    }

    // 1. Parsing
    start[Module] pt;
    try {
        pt = parse(#start[Module], src);
    } catch ParseError(loc at): {
        println(jsonResult(false, modName, false, false, false, [], [], [], "Error de parsing en linea <at.begin.line>, columna <at.begin.column>", "", "", "null"));
        return;
    } catch value e: {
        println(jsonResult(false, modName, false, false, false, [], [], [], "Error de parsing: <e>", "", "", "null"));
        return;
    }

    // 2. Chequeo de tipos y reglas semánticas (TypePal: Parte A + Parte B)
    TModel model = collectAndSolve(pt, config = tconfig());
    list[str] tcErrs = [];
    list[str] semErrs = [];

    for (m <- model.messages, error(str msg, loc at) := m) {
        str formatted = "[Linea <at.begin.line>:<at.begin.column>] <msg>";
        if (isObjectSemanticError(msg)) {
            semErrs += [formatted];
        } else {
            tcErrs += [formatted];
        }
    }

    bool tcOk = isEmpty(tcErrs);
    bool semOk = isEmpty(semErrs);

    // 3. Construcción del AST y serialización a JSON
    AST::Module ast;
    try {
        ast = implode(#AST::Module, pt);
    } catch value e: {
        println(jsonResult(false, modName, true, tcOk, semOk, tcErrs, semErrs, [], "Error construyendo AST: <e>", "", "", "null"));
        return;
    }

    str astJson = moduleToJson(ast);
    int objCount = size([d | d <- (ast.defs + ast.otherDefs), objectDef(_) := d]);
    int methodCount = size([d | d <- (ast.defs + ast.otherDefs), methodDef(_) := d]);
    str resumen = "Objetos: <objCount> | Metodos globales: <methodCount>";

    if (!tcOk || !semOk) {
        println(jsonResult(false, modName, true, tcOk, semOk, tcErrs, semErrs, [], "", "", resumen, astJson));
        return;
    }

    // 4. Ejecución
    list[str] output = [];
    try {
        output = Eval::runCapturing(ast);
    } catch str errMsg: {
        println(jsonResult(false, modName, true, true, true, [], [], [], "Error en ejecución: <errMsg>", "", resumen, astJson));
        return;
    } catch value e: {
        println(jsonResult(false, modName, true, true, true, [], [], [], "Error en ejecución: <e>", "", resumen, astJson));
        return;
    }

    println(jsonResult(true, modName, true, true, true, [], [], output, "", "", resumen, astJson));
}

// ============================================================================
// Serialización JSON del AST — Parte A (Objetos, Genéricos, Métodos, Tipos)
// ============================================================================

str moduleToJson(prog(list[Definition] defs, MainMethod main, list[Definition] otherDefs)) =
    jsonObj([
        <"type", "\"prog\"">,
        <"defs", jsonRawArr([defToJson(d) | d <- defs])>,
        <"main", mainToJson(main)>,
        <"otherDefs", jsonRawArr([defToJson(d) | d <- otherDefs])>
    ]);

str defToJson(objectDef(DefObject obj)) =
    jsonObj([<"type", "\"objectDef\"">, <"object", defObjectToJson(obj)>]);

str defToJson(methodDef(DefMethod m)) =
    jsonObj([<"type", "\"methodDef\"">, <"method", defMethodToJson(m)>]);

str mainToJson(mainMethod(Block body)) =
    jsonObj([<"type", "\"mainMethod\"">, <"body", blockToJson(body)>]);

str defObjectToJson(defObject(TypeId name, list[GenericParams] params, list[Extends] parent,
                              list[Constructor] constructor, list[ObjectBody] body)) {
    list[str] gParams = ([AST::genericParams(list[GenericParameter] ps)] := params) ? [genericParamToJson(p) | p <- ps] : [];
    str parentJson = ([AST::extends(TypeId sup)] := parent)
        ? jsonObj([<"type", "\"extends\"">, <"superType", "\"<esc(sup)>\"">])
        : "null";
    list[str] ctorParams = ([AST::constructor(list[ParamDecl] ps)] := constructor) ? [paramDeclToJson(p) | p <- ps] : [];
    list[str] membersJson = ([AST::objectBody(list[Member] ms)] := body) ? [memberToJson(m) | m <- ms] : [];

    return jsonObj([
        <"type", "\"defObject\"">,
        <"name", "\"<esc(name)>\"">,
        <"params", jsonRawArr(gParams)>,
        <"parent", parentJson>,
        <"constructor", jsonRawArr(ctorParams)>,
        <"body", jsonRawArr(membersJson)>
    ]);
}

str genericParamToJson(genericParameter(list[Variance] variance, TypeId name)) {
    str varStr = "";
    if ([AST::plus()] := variance) varStr = "+";
    else if ([AST::minus()] := variance) varStr = "-";
    return jsonObj([
        <"type", "\"genericParameter\"">,
        <"variance", "\"<varStr>\"">,
        <"name", "\"<esc(name)>\"">
    ]);
}

str memberToJson(field(Declaration d)) =
    jsonObj([<"type", "\"field\"">, <"field", declToJson(d)>]);

str memberToJson(method(DefMethod m)) =
    jsonObj([<"type", "\"method\"">, <"method", defMethodToJson(m)>]);

str defMethodToJson(qualifiedMethod(TypeId owner, Id name, list[MethodParam] params,
                                    list[Type] returnType, list[MethodBody] qualifiedBody)) =
    jsonObj([
        <"type", "\"qualifiedMethod\"">,
        <"owner", "\"<esc(owner)>\"">,
        <"name", "\"<esc(name)>\"">,
        <"params", jsonRawArr([methodParamToJson(p) | p <- params])>,
        <"returnType", ([Type rt] := returnType) ? typeToJson(rt) : "null">,
        <"qualifiedBody", ([MethodBody mb] := qualifiedBody) ? methodBodyToJson(mb) : "null">
    ]);

str defMethodToJson(memberMethod(list[Override] ov, Id name, list[MethodParam] params,
                                 list[Type] returnType, MethodBody body)) =
    jsonObj([
        <"type", "\"memberMethod\"">,
        <"override", (size(ov) > 0) ? "true" : "false">,
        <"name", "\"<esc(name)>\"">,
        <"params", jsonRawArr([methodParamToJson(p) | p <- params])>,
        <"returnType", ([Type rt] := returnType) ? typeToJson(rt) : "null">,
        <"body", methodBodyToJson(body)>
    ]);

str methodParamToJson(methodParam(Id name, Type paramType)) =
    jsonObj([
        <"type", "\"methodParam\"">,
        <"name", "\"<esc(name)>\"">,
        <"paramType", typeToJson(paramType)>
    ]);

str methodBodyToJson(bodyBlock(Block b)) =
    jsonObj([<"type", "\"bodyBlock\"">, <"blockBody", blockToJson(b)>]);

str methodBodyToJson(bodyExpression(Expression e)) =
    jsonObj([<"type", "\"bodyExpression\"">, <"exprBody", exprToJson(e)>]);

str typeToJson(primitive(PrimitiveType p)) =
    jsonObj([<"type", "\"primitive\"">, <"prim", "\"<primName(p)>\"">]);

str primName(AST::string())    = "String";
str primName(AST::integer())   = "Integer";
str primName(AST::boolean())   = "Boolean";
str primName(AST::character()) = "Char";

str typeToJson(user(AST::userType(TypeId name, list[TypeArgs] args))) {
    list[str] tArgs = ([AST::typeArgs(list[Type] ts)] := args) ? [typeToJson(t) | t <- ts] : [];
    return jsonObj([
        <"type", "\"userType\"">,
        <"name", "\"<esc(name)>\"">,
        <"args", jsonRawArr(tArgs)>
    ]);
}

str bindingName(AST::val()) = "val";
str bindingName(AST::var()) = "var";

str paramDeclToJson(paramDecl(Binding mode, Id name, Type paramType)) =
    jsonObj([
        <"type", "\"paramDecl\"">,
        <"mode", "\"<bindingName(mode)>\"">,
        <"name", "\"<esc(name)>\"">,
        <"paramType", typeToJson(paramType)>
    ]);

str declToJson(declaration(Binding mode, Id name, list[Type] declaredType, Expression expr)) =
    jsonObj([
        <"type", "\"declaration\"">,
        <"mode", "\"<bindingName(mode)>\"">,
        <"name", "\"<esc(name)>\"">,
        <"declaredType", ([Type dt] := declaredType) ? typeToJson(dt) : "null">,
        <"expr", exprToJson(expr)>
    ]);

str blockToJson(block(list[Instruction] insts)) =
    jsonObj([
        <"type", "\"block\"">,
        <"instructions", jsonRawArr([instToJson(i) | i <- insts])>
    ]);

str instToJson(decl(Declaration d)) =
    jsonObj([<"type", "\"decl\"">, <"decl", declToJson(d)>]);

str instToJson(expr(Expression e)) =
    jsonObj([<"type", "\"expr\"">, <"expr", exprToJson(e)>]);

str instToJson(control(ForLoop loop)) =
    jsonObj([<"type", "\"control\"">, <"loop", forToJson(loop)>]);

// Ganchos para Parte B (expresiones y bucles for)
str exprToJson(Expression e) = Json::exprJson(e);
str forToJson(forLoop(IterationPattern pattern, Expression source, Block body)) =
    jsonObj([
        <"type", "\"forLoop\"">,
        <"pattern", "\"<esc("<pattern>")>\"">,
        <"source", exprToJson(source)>,
        <"body", blockToJson(body)>
    ]);