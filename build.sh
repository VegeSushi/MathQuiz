ca65 -t none main.asm -o main.o
ld65 -C cart_link.ld main.o -o quiz.bin