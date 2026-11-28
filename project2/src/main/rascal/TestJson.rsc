module TestJson

import IO;
import String;
import Main;

void checkJson(str label, str source) {
  str result = Main::runSourceJson(source);
  if (startsWith(result, "{\"status\":\"ok\""))
    println("[OK] <label>: status ok");
  else if (startsWith(result, "{\"status\":\"fail\""))
    println("[OK] <label>: status fail");
  else
    println("[FALLA] <label>: respuesta JSON inesperada");
}

void main(list[str] args=[]) {
  str good = readFile(|cwd:///examples/expresiones.ol|);
  str bad = readFile(|cwd:///examples/error_tipo.ol|);
  checkJson("Programa correcto", good);
  checkJson("Programa con error", bad);
}
