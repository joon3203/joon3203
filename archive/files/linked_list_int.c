#include <stdio.h>
#include <stdlib.h>

typedef struct Node {
    int data;
    struct Node *next;
} Node;

Node *createNode(int data) {
    Node *cur = malloc(sizeof *cur);
    if (cur == NULL) exit(EXIT_FAILURE);
    cur->data = data;
    cur->next = NULL;
    return cur;
}

Node *append(Node *head, int data) {
    Node *cur = createNode(data);
    if (head == NULL) return cur;
    Node *p = head;
    while (p->next != NULL) p = p->next;
    p->next = cur;
    return head;
}

int printList(Node *head) {
    int cnt = 0;
    Node *p = head;
    while (p != NULL) {
        printf("%d -> ", p->data);
        cnt++;
        p = p->next;
    }
    puts("NULL");
    return cnt;
}

void freeList(Node *head) {
    while (head != NULL) {
        Node *temp = head;
        head = head->next;
        free(temp);
    }
}

int main(void) {
    Node *head = NULL;
    int num;
    for (int i = 0; i < 5; i++) {
        if (scanf("%d", &num) != 1) {
            freeList(head);
            return EXIT_FAILURE;
        }
        head = append(head, num);
        printList(head);
    }
    freeList(head);
    return 0;
}
