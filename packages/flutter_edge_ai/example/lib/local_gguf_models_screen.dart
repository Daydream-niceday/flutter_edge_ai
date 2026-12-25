
import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:file_picker/file_picker.dart';


class LocalGgufModelsScreen extends StatefulWidget {
  const LocalGgufModelsScreen({super.key});

  @override
  State<LocalGgufModelsScreen> createState() =>
      _LocalGgufModelsScreenState();
}

class _LocalGgufModelsScreenState
    extends State<LocalGgufModelsScreen> {
  bool _isImporting = false;
  int _progress = 0;

  final List<String> _importedModels = [];
final TextEditingController _promptController =
    TextEditingController();

String _answer = '';
bool _isGenerating = false;
InferenceModel? _loadedModel;
  InferenceChat? _chat;

  Future<void> _pickAndImportModel() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gguf'],
        allowMultiple: false,
        withData: false,
      );

      if (result == null || result.files.isEmpty) {
        return;
      }

      final file = result.files.first;
      final path = file.path;

      if (path == null || !path.startsWith('/')) {
        _showMessage(
          '无法获取文件的绝对路径，请重新选择本地文件。',
        );
        return;
      }

      setState(() {
        _isImporting = true;
        _progress = 0;
      });

      // Qwen3 原始混合版使用 ModelType.qwen3。
      final installation = await FlutterEdgeAi.installModel(
        modelType: ModelType.qwen3,
        fileType: ModelFileType.gguf,
      )
          .fromFile(path)
          .withProgress((value) {
            if (mounted) {
              setState(() {
                _progress = value;
              });
            }
          })
          .install(activate: false);

      final model = await FlutterEdgeAi.openModel(
        installation.spec,
        preferredBackend: PreferredBackend.gpu,
      );

      await model.close();
      if (!mounted) return;

      setState(() {
        if (!_importedModels.contains(file.name)) {
          _importedModels.add(file.name);
        }
        _isImporting = false;
      });

      _showMessage(
        '导入登记成功：${installation.modelId}',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isImporting = false;
      });

      _showMessage('导入失败：$e');
    }
  }

  Future<void> _sendMessage() async {
    if (_loadedModel == null || _isGenerating) return;

    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) return;

    setState(() {
      _isGenerating = true;
      _answer = '';
    });

    try {
      _chat ??= await _loadedModel!.openChat();

      await _chat!.addQuery(
        Message.text(text: prompt, isUser: true),
      );

      await for (final response
          in _chat!.generateChatResponseAsync()) {
        if (response is TextResponse) {
          if (!mounted) return;

          setState(() {
            _answer += response.token;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _answer = '生成失败：$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Local GGUF Models'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.folder_open,
              size: 64,
              color: Colors.deepPurple,
            ),
            const SizedBox(height: 16),
            const Text(
              '本地 GGUF 模型管理',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '选择手机中已有的 GGUF 模型文件。',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isImporting
                  ? null
                  : _pickAndImportModel,
              icon: const Icon(Icons.add),
              label: const Text('导入 GGUF 模型'),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _promptController,
              decoration: const InputDecoration(
                labelText: '输入问题',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            if (_answer.isNotEmpty)
              SelectableText(_answer),
            if (_isImporting) ...[
              const SizedBox(height: 24),
              LinearProgressIndicator(
                value: _progress / 100,
              ),
              const SizedBox(height: 8),
              Text(
                '正在登记模型：$_progress%',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 24),
            const Text(
              '本次导入的模型',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _importedModels.isEmpty
                  ? const Center(
                      child: Text('还没有导入模型'),
                    )
                  : ListView.builder(
                      itemCount: _importedModels.length,
                      itemBuilder: (context, index) {
                        return ListTile(
                          leading: const Icon(
                            Icons.memory,
                            color: Colors.deepPurple,
                          ),
                          title: Text(
                            _importedModels[index],
                          ),
                          subtitle: const Text('GGUF 模型'),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
