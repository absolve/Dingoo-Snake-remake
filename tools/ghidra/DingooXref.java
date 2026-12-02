// Ghidra 脚本：查某个地址被谁引用（用于顺藤摸瓜找"谁用了这个字符串/全局变量"）
// 用法：targets.txt 里每行 "名字<TAB>0x地址"，脚本打印每条引用的所在函数
// analyzeHeadless ... -process code_80A00000.bin -noanalysis \
//   -scriptPath tools/ghidra -postScript DingooXref.java
import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.symbol.Reference;
import ghidra.program.model.symbol.ReferenceIterator;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;

public class DingooXref extends GhidraScript {

	private static final String DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	@Override
	public void run() throws Exception {
		try (BufferedReader r = new BufferedReader(new FileReader(new File(DIR + "\\targets.txt")))) {
			String line;
			while ((line = r.readLine()) != null) {
				line = line.trim();
				if (line.isEmpty() || line.startsWith("#")) {
					continue;
				}
				String[] p = line.split("\t");
				if (p.length < 2) {
					continue;
				}
				Address addr = toAddr(p[1]);
				ReferenceIterator it = currentProgram.getReferenceManager().getReferencesTo(addr);
				int count = 0;
				println("== " + p[0] + " (" + p[1] + ")");
				while (it.hasNext()) {
					Reference ref = it.next();
					Address from = ref.getFromAddress();
					Function f = getFunctionContaining(from);
					println("   from 0x" + from + "  in " + (f == null ? "(无函数)" : f.getName() + " @" + f.getEntryPoint()));
					count++;
					if (count > 40) {
						break;
					}
				}
				if (count == 0) {
					println("   没有引用");
				}
			}
		}
	}
}
