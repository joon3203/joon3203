#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct linked_list {
    char *name;
    struct linked_list *next;
};
typedef struct linked_list NODE;
typedef NODE *LINK;

LINK createNode(const char *name) {
    LINK cur = malloc(sizeof *cur);
    if (cur == NULL) exit(EXIT_FAILURE);
    cur->name = malloc(strlen(name) + 1);
    if (cur->name == NULL) {
        free(cur);
        exit(EXIT_FAILURE);
    }
    strcpy(cur->name, name);
    cur->next = NULL;
    return cur;
}

LINK append(LINK head, LINK cur) {
    if (head == NULL) return cur;
    LINK nextNode = head;
    while (nextNode->next != NULL)
        nextNode = nextNode->next;
    nextNode->next = cur;
    return head;
}

int printList(LINK head) {
    int cnt = 0;
    LINK nextNode = head;
    while (nextNode != NULL) {
        printf("%d: %s\n", ++cnt, nextNode->name);
        nextNode = nextNode->next;
    }
    return cnt;
}

void freeList(LINK head) {
    while (head != NULL) {
        LINK temp = head;
        head = head->next;
        free(temp->name);
        free(temp);
    }
}

int main(void) {
    LINK head = NULL;
    head = append(head, createNode("C"));
    head = append(head, createNode("C++"));
    head = append(head, createNode("Java"));
    head = append(head, createNode("C#"));
    int count = printList(head);
    printf("Total: %d\n", count);
    freeList(head);
    return 0;
}
