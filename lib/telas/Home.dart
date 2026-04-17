import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart'; //biblioteca para uasr bluetooth classico
import 'package:permission_handler/permission_handler.dart'; //biblioteca para solicitar permissões para o usuario
import 'dart:typed_data'; // convete os texto para enviar via serial bluetooth

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<IconData> list_icon = [Icons.bed,Icons.bed,Icons.kitchen,Icons.weekend,Icons.garage];
  List<String> lista_comodo = ["Quarto 1","Quarto 2","Cozinha","Sala","Garagem"];
  List<bool> status_lamp = [false,false,false,false,false];
  List<BluetoothDevice> dispositivosPareados = []; // cria uma lista para armazenar os dispositivo pareados
  BluetoothConnection? connection; //cria uma instancia do conexão do bluetooth
  List<int> listaStatus = [];


  @override
  void initState() { //sobreescreve a função initState, dessa forma podemos execultar comando antes do APp ou a tela iniciar
    super.initState();
    verificarBluetooth(); //chama função para verificar status do bluetooth, se está ligado ou não
  }

  Future<void> verificarBluetooth() async { //função para verificar status do bluetooth, se está ligado ou não
    await pedirPermissoesBluetooth(); //chama a função para solicitar permissões ao usuario
    bool? statusPermissao = await FlutterBluetoothSerial.instance.isEnabled; // apos as permissões essa função retorna um valor tipo bool para verificar se
                                                                             // as permissões foram concedida e o bluetooth está ligado
    if(statusPermissao == true){
      Future.delayed(Duration.zero,(){//Como a funções foram chamada dentro da função init a tela ainda não está pronto
                                      // essa função faz com que o alertDialog seja execultada apenas depois que finalizar a tela
        mostrarDialogoBluetooth();
      });
    }
  }

  Future<void> pedirPermissoesBluetooth() async { //função pára solicitar permissões ao usuario
    await [
      Permission.bluetoothScan, // permite scannear dispositivos já pareado
      Permission.bluetoothConnect, //permite conectar
      Permission.location, //Permissão para acessar a gps do celular
    ].request(); // chama o metodo de requisições da biblioteca permission_handler.dart
  }

  void mostrarDialogoBluetooth(){ // função para solicitar ao usuario ligar o bluetooth
    showDialog( //abre o alertDialog
        context: context,  // mostra qual contexto está inserido ou qual tela sera aberto o alertDialog
        barrierDismissible: false, //impede o usuario clicar fora da Dialog
        builder: (context){  //construi o layout do Dialog
            return AlertDialog(  //função para retornar um Dialog
              title: Text("Bluetooth desligado"), // Titulo
              content: Text("Deseja ligar o Bluetooth?"), //Pode colocar oq ue quiser aqui texto, colunm ...
              actions: [ // botões de ação. é uma lista de itens
                TextButton(
                  onPressed: () { // função quando precionado o botão cancelar
                    Navigator.pop(context); //apenas fecha o Dialog
                  },
                  child: Text("Cancelar"), //Coloca um texto dentro do botão
                ),
                ElevatedButton(
                  onPressed: () async { //função quando precionado o botão Ligar
                    bool? resultado = await FlutterBluetoothSerial.instance.requestEnable(); //liga o bluetooth e muda o resultado pra true

                    if (resultado == true) { //verifica o status do bluetooth
                      Navigator.pop(context); // fecha o Dialog
                    }
                  },
                  child: Text("Ligar"), //Texto do botão bluetooth
                ),
              ],
            );
        }
    );
  }

  Future<void> carregarDispositivosPareados() async {
    //mostra a lista de dispositivos pareado no celular do usuario
    await pedirPermissoesBluetooth(); //verifica novamente as permissões
    bool? bluetoothLigado = await FlutterBluetoothSerial.instance.isEnabled; //verifica novamente se o bluetooth está ligado

    if (bluetoothLigado != true) { //se tiver desligado, solicita para ligar novamente
      mostrarDialogoBluetooth();
      return;
    }

    List<BluetoothDevice> lista = await FlutterBluetoothSerial.instance.getBondedDevices(); //salva os dispositivos em uma lista de BluetoothDevice

    setState(() { //atualiza a tela
      dispositivosPareados = lista; // a lista de dispositivo é salva na lista de dispositivos Pareado.
    });

    mostrarDialogDispositivos(); //abre um DIalog para usuario escolher o dispositovo

  }

  void mostrarDialogDispositivos() { //mostrar a lista de despositivos pareado
    showDialog( //abre o Dialog
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Selecione o Dispositivo"),
          content: SizedBox( // cria uma caixa que pode definir o tamanho.
            width: MediaQuery.of(context).size.width * 0.8, //define a largura
            height: MediaQuery.of(context).size.height * 0.4, //define a altura
            child: dispositivosPareados.isEmpty // verifica se a lista esta vazia
                ? Center(child: Text("Nenhum dispositivo pareado")) // se tiver vazia mostra esse texto
                : ListView.builder( // se não tiver vazia cria um listview para mostrar os dispositivos pareado
              itemCount: dispositivosPareados.length, //informa o tamanho da lista, nesse caso a lista tem o mesmo tamanho da lista de dispositivoPareado
              itemBuilder: (context, index) { //cria uma função para construir o listview
                return ListTile(
                  title: Text(dispositivosPareados[index].name ?? "Sem nome"),
                  subtitle: Text(dispositivosPareados[index].address),
                  onTap: () async { //cria uma função assincrona quando seleciona um dispositivo
                    final navigator = Navigator.of(context); // 🔥 salva antes
                    navigator.pop(); // fecha lista
                    mostrarDialogConectando();//chama um Dialog para uma barra de progresso circular esperando connectar o dispositivo

                    try { //try e catch testa uma determinada etapa do código se ter erro não vai fechar seu App e pode ajudar a identificar o erro
                      connection = await BluetoothConnection.toAddress(dispositivosPareados[index].address); //Conecte ao dispositivo Bluetooth usando o endereço MAC dele e guarde a conexão

                      navigator.pop(); // 🔥 fecha loading com navigator salvo

                      if (connection?.isConnected ?? false) {
                        mostrarMensagem("Conectado ao ${dispositivosPareados[index].name ?? "dispositivo"}");
                        enviarTextoBluetooth('status');
                        verificarStatus();



                      } else {
                        mostrarMensagem("Não foi possível conectar");
                      }
                    } catch (e) {
                      navigator.pop(); // 🔥 fecha loading

                      print("Erro ao conectar: $e");
                      mostrarMensagem("Erro ao conectar no dispositivo");
                    }
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  void mostrarDialogConectando() { //cria uma Dialog para uma barra de progresso circular esperando connectar o dispositivo
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Expanded(
                child: Text("Tentando conectar ao dispositivo..."),
              ),
            ],
          ),
        );
      },
    );
  }

  void mostrarMensagem(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        duration: Duration(seconds: 2),
      ),
    );
  }


  void enviarTextoBluetooth(String statusStringEnv) async { // função para enviar texto

    if (connection == null || !(connection?.isConnected ?? false)) { //verifica se está connectado com um bluetooth
      mostrarMensagem("Nenhum dispositivo conectado"); // caso não tenha conexão mostra um snackBar que não está connectado
      return;
    }

    try { //tenta enviar o texto
      connection!.output.add(Uint8List.fromList("$statusStringEnv\r\n".codeUnits));//envia um texto para o arduino via bluetooth
      await connection!.output.allSent; //Espere até que TODOS os dados enviados realmente saiam pelo Bluetooth

      print("Texto enviado: $statusStringEnv");
      //mostrarMensagem("Enviado: $statusStringEnv");
    } catch (e) {
      print("Erro ao enviar texto: $e");
      mostrarMensagem("Erro ao enviar comando");
    }
  }
  String statusString= '';

  void converterStatusString(int index){
    statusString = "";
    if(listaStatus[index] == 0){
      listaStatus[index] = 1;
    }else{
      listaStatus[index] = 0;
    }
    for(int i = 0; i < listaStatus.length;i++){
      statusString = statusString + listaStatus[i].toString();
    }
    print("converterStatusString" + statusString);
    enviarTextoBluetooth(statusString);
  }
  //String statusString= '';
  void verificarStatus() {
    statusString = '';

    connection!.input!.listen((Uint8List data) {
      statusString += String.fromCharCodes(data);

      print('Texto recebido bruto: [$statusString]');

      if (statusString.contains("\n")) {
        String mensagemCompleta = statusString.split("\n")[0].trim();

        print('Mensagem completa: [$mensagemCompleta]');

        statusString = '';

        listaStatus = mensagemCompleta
            .replaceAll(RegExp(r'[^0-9]'), '')
            .split('')
            .map((e) => int.parse(e))
            .toList();

        print("Lista Status: $listaStatus");

        converterStatus();
      }
    });
  }

  void converterStatus() {
    if (listaStatus.length < 5) {
      print("listaStatus ainda não tem 5 posições");
      return;
    }

    setState(() {
      for (int i = 0; i < 5; i++) {
        status_lamp[i] = listaStatus[i] != 0;
      }
    });
  }
  Future<void> desconectarBluetooth() async {
    if (connection == null) {
      mostrarMensagem("Nenhum dispositivo conectado");
      return;
    }

    try {
      await connection!.finish(); // fecha a conexão
      connection = null;

      mostrarMensagem("Dispositivo desconectado");
      setState(() {});
    } catch (e) {
      print("Erro ao desconectar: $e");
      mostrarMensagem("Erro ao desconectar");
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: Text("Automação Residencial",style: TextStyle(
          color: Colors.white
        ),),
        ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: EdgeInsets.all(8),
                child: ElevatedButton(onPressed: () async {
                  await carregarDispositivosPareados();
                },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(0),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                    ),
                    child: Text("Connectar Bluetooth")),
              ),
              Expanded(
                  child: GridView.builder(
                    itemCount: lista_comodo.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2),
                      itemBuilder: (context,index){
                      return Padding(padding: EdgeInsets.all(8),
                        child: Material(
                          color: Colors.green,
                          child: LayoutBuilder(builder: (context,constraints){
                              final iconSize = constraints.maxWidth * 0.28;
                              final fontSize = constraints.maxWidth * 0.09;
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(list_icon[index],color: Colors.white,size: iconSize),
                                  Text(lista_comodo[index],style: TextStyle(color: Colors.white,fontSize: fontSize)),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text("OFF",style: TextStyle(color: Colors.white),),
                                      Switch(
                                          thumbColor: const WidgetStatePropertyAll(Colors.white),
                                          trackColor: const WidgetStatePropertyAll(Colors.greenAccent),
                                          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
                                          trackOutlineWidth: const WidgetStatePropertyAll(0),
                                        value: status_lamp[index], onChanged: (context){
                                              converterStatusString(index);


                                      }),
                                      Text("ON",style: TextStyle(color: Colors.white),)
                                    ],
                                  )
                                ],
                              );
                            }),

                        ),
                      );
                      }
                  )
              ),Padding(padding: EdgeInsets.all(8),
                child: ElevatedButton(onPressed: desconectarBluetooth,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(0),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                    ),
                    child: Text("Desconnectar Bluetooth")),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
