module Json

import String;
import List;
import AST;

str jsonString(str s) =
  "\"" + replaceAll(replaceAll(replaceAll(replaceAll(replaceAll(s, "\\", "\\\\"), "\"", "\\\""), "\n", "\\n"), "\r", "\\r"), "\t", "\\t") + "\"";

str exprJson(literal(intLit(str n))) = "{\"type\":\"literal\",\"kind\":\"Integer\",\"value\":<n>}";
str exprJson(literal(trueLit())) = "{\"type\":\"literal\",\"kind\":\"Boolean\",\"value\":true}";
str exprJson(literal(falseLit())) = "{\"type\":\"literal\",\"kind\":\"Boolean\",\"value\":false}";
str exprJson(literal(charLit(str c))) = "{\"type\":\"literal\",\"kind\":\"Char\",\"value\":<jsonString(c)>}";
str exprJson(literal(stringLit(plain(str text)))) =
  "{\"type\":\"literal\",\"kind\":\"String\",\"value\":<jsonString(text)>}";
str exprJson(literal(stringLit(interpolated(StrPre pre, Expression expr, StrTail tail)))) =
  "{\"type\":\"literal\",\"kind\":\"String\",\"interpolation\":[<exprJson(expr)>]}";
str exprJson(literal(stringLit(interpolatedName(StrPreSimple pre, str name, StrTailSimple tail)))) =
  "{\"type\":\"literal\",\"kind\":\"String\",\"interpolationName\":\"<name>\"}";
str exprJson(variable(str name)) = "{\"type\":\"variable\",\"name\":\"<name>\"}";
str exprJson(call(str name, list[Expression] args)) =
  "{\"type\":\"call\",\"name\":\"<name>\",\"args\":[<intercalate(", ", [exprJson(a) | a <- args])>]}";
str exprJson(paren(Expression e)) = "{\"type\":\"paren\",\"expression\":<exprJson(e)>}";
str exprJson(newObject(Type t, list[ObjectBody] body)) =
  "{\"type\":\"new\",\"objectType\":<typeJson(t)>,\"body\":[]}";
str exprJson(newObjectArgs(Type t, NewArgs args, list[ObjectBody] body)) =
  "{\"type\":\"new\",\"objectType\":<typeJson(t)>,\"args\":[<newArgsJson(args)>],\"body\":[]}";
str memberNameJson(lower(str name)) = "<name>";
str memberNameJson(upper(str name)) = "<name>";
str exprJson(memberAccess(Expression target, MemberName member)) =
  "{\"type\":\"memberAccess\",\"target\":<exprJson(target)>,\"member\":\"<memberNameJson(member)>\"}";
str exprJson(methodCall(Expression target, MemberName member, list[Expression] args)) =
  "{\"type\":\"methodCall\",\"target\":<exprJson(target)>,\"member\":\"<memberNameJson(member)>\",\"args\":[<intercalate(", ", [exprJson(a) | a <- args])>]}";
str exprJson(range(Expression from, Expression to)) =
  "{\"type\":\"range\",\"from\":<exprJson(from)>,\"to\":<exprJson(to)>}";
str exprJson(lambda(IterationPattern param, Expression result)) =
  "{\"type\":\"lambda\",\"param\":\"<param>\",\"result\":<exprJson(result)>}";
str exprJson(conditional(Expression cond, Expression thenBranch, Expression elseBranch)) =
  "{\"type\":\"conditional\",\"condition\":<exprJson(cond)>,\"then\":<exprJson(thenBranch)>,\"else\":<exprJson(elseBranch)>}";
str exprJson(power(Expression lhs, Expression rhs)) = "{\"type\":\"power\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(add(Expression lhs, Expression rhs)) = "{\"type\":\"add\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(sub(Expression lhs, Expression rhs)) = "{\"type\":\"sub\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(mul(Expression lhs, Expression rhs)) = "{\"type\":\"mul\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(div(Expression lhs, Expression rhs)) = "{\"type\":\"div\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(modulo(Expression lhs, Expression rhs)) = "{\"type\":\"modulo\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(andExpr(Expression lhs, Expression rhs)) = "{\"type\":\"and\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(orExpr(Expression lhs, Expression rhs)) = "{\"type\":\"or\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(lt(Expression lhs, Expression rhs)) = "{\"type\":\"lt\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(gt(Expression lhs, Expression rhs)) = "{\"type\":\"gt\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(le(Expression lhs, Expression rhs)) = "{\"type\":\"le\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(ge(Expression lhs, Expression rhs)) = "{\"type\":\"ge\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(ne(Expression lhs, Expression rhs)) = "{\"type\":\"ne\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(eq(Expression lhs, Expression rhs)) = "{\"type\":\"eq\",\"left\":<exprJson(lhs)>,\"right\":<exprJson(rhs)>}";
str exprJson(neg(Expression e)) = "{\"type\":\"neg\",\"expression\":<exprJson(e)>}";
str exprJson(Expression e) = "{\"type\":\"expression\",\"repr\":\"<e>\"}";

str blockJson(block(list[Instruction] instructions)) =
  "{\"type\":\"block\",\"instructions\":[<intercalate(", ", [instructionJson(i) | i <- instructions])>]}";

str instructionJson(decl(Declaration d)) = "{\"type\":\"declaration\",\"decl\":\"<d>\"}";
str instructionJson(expr(Expression e)) = "{\"type\":\"expression\",\"expression\":<exprJson(e)>}";
str instructionJson(control(forLoop(IterationPattern pattern, Expression source, Block body))) =
  "{\"type\":\"for\",\"pattern\":\"<pattern>\",\"source\":<exprJson(source)>,\"body\":<blockJson(body)>}";

str newArgsJson(newArgs(list[Expression] args)) =
  intercalate(", ", [exprJson(a) | a <- args]);

str bindingJson(val()) = "\"val\"";
str bindingJson(var()) = "\"var\"";

str primitiveJson(PrimitiveType p) = "{\"type\":\"primitive\",\"name\":\"<p>\"}";
str userTypeJson(UserType u) = "{\"type\":\"user\",\"name\":\"<u.name>\",\"args\":\"<u.args>\"}";
str typeJson(primitive(PrimitiveType p)) = primitiveJson(p);
str typeJson(user(UserType u)) = userTypeJson(u);

str declarationJson(declaration(Binding mode, str name, list[Type] declaredType, Expression expr)) =
  "{\"type\":\"declaration\",\"binding\":<bindingJson(mode)>,\"name\":\"<name>\",\"declaredType\":[<intercalate(", ", [typeJson(t) | t <- declaredType])>],\"expression\":<exprJson(expr)>}";

str paramDeclJson(paramDecl(Binding mode, str name, Type paramType)) =
  "{\"type\":\"paramDecl\",\"binding\":<bindingJson(mode)>,\"name\":\"<name>\",\"paramType\":<typeJson(paramType)>}";

str methodParamJson(methodParam(str name, Type paramType)) =
  "{\"type\":\"methodParam\",\"name\":\"<name>\",\"paramType\":<typeJson(paramType)>}";

str methodBodyJson(bodyBlock(Block body)) = "{\"type\":\"block\",\"body\":<blockJson(body)>}";
str methodBodyJson(bodyExpression(Expression expr)) = "{\"type\":\"expression\",\"expression\":<exprJson(expr)>}";

str defMethodJson(qualifiedMethod(str owner, str name, list[MethodParam] params, list[Type] returnType, list[MethodBody] bodies)) =
  "{\"type\":\"qualifiedMethod\",\"owner\":\"<owner>\",\"name\":\"<name>\",\"params\":[<intercalate(", ", [methodParamJson(p) | p <- params])>],\"returnType\":[<intercalate(", ", [typeJson(t) | t <- returnType])>],\"body\":[<intercalate(", ", [methodBodyJson(b) | b <- bodies])>]}";
str overrideJson(list[Override] overrides) = size(overrides) > 0 ? "true" : "false";
str defMethodJson(memberMethod(list[Override] overrides, str name, list[MethodParam] params, list[Type] returnType, MethodBody body)) =
  "{\"type\":\"memberMethod\",\"override\":<overrideJson(overrides)>,\"name\":\"<name>\",\"params\":[<intercalate(", ", [methodParamJson(p) | p <- params])>],\"returnType\":[<intercalate(", ", [typeJson(t) | t <- returnType])>],\"body\":<methodBodyJson(body)>}";

str memberJson(field(Declaration field)) = "{\"type\":\"field\",\"declaration\":<declarationJson(field)>}";
str memberJson(method(DefMethod method)) = "{\"type\":\"method\",\"method\":<defMethodJson(method)>}";
str objectBodyJson(objectBody(list[Member] members)) =
  "{\"type\":\"objectBody\",\"members\":[<intercalate(", ", [memberJson(m) | m <- members])>]}";

str genericParamJson(genericParameter(list[Variance] variance, str name)) =
  "{\"type\":\"genericParameter\",\"variance\":\"<variance>\",\"name\":\"<name>\"}";
str genericParamsJson(genericParams(list[GenericParameter] params)) =
  "{\"type\":\"genericParams\",\"params\":[<intercalate(", ", [genericParamJson(p) | p <- params])>]}";
str extendsJson(extends(str superType)) = "{\"type\":\"extends\",\"superType\":\"<superType>\"}";
str constructorJson(constructor(list[ParamDecl] params)) =
  "{\"type\":\"constructor\",\"params\":[<intercalate(", ", [paramDeclJson(p) | p <- params])>]}";

str defJson(objectDef(defObject(str name, list[GenericParams] params, list[Extends] parent, list[Constructor] constructor, list[ObjectBody] body))) =
  "{\"type\":\"object\",\"name\":\"<name>\",\"genericParams\":[<intercalate(", ", [genericParamsJson(p) | p <- params])>],\"extends\":[<intercalate(", ", [extendsJson(p) | p <- parent])>],\"constructors\":[<intercalate(", ", [constructorJson(c) | c <- constructor])>],\"body\":[<intercalate(", ", [objectBodyJson(b) | b <- body])>]}";
str defJson(methodDef(DefMethod d)) = defMethodJson(d);

str moduleJson(AST::Module m) {
  if (prog(list[Definition] defs, mainMethod(Block body), list[Definition] otherDefs) := m)
    return "{\"type\":\"module\",\"definitions\":[<intercalate(", ", [defJson(d) | d <- defs + otherDefs])>],\"main\":<blockJson(body)>}";
  return "{\"type\":\"module\",\"value\":\"<m>\"}";
}
