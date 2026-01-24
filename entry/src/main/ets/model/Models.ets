export interface IForumService {
  id: string;
  name: string;
  logo: string | Resource;
  
  login?(username: string, password: string): Promise<boolean>;
  fetchCategories(): Promise<Community[]>;
  fetchCategoryThreads(community: Community, page: number): Promise<Thread[]>;
  fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult>;
  postComment(threadId: string, content: string, parentId?: string): Promise<boolean>;
}

export enum ForumSiteId {
  FourD4Y = '4d4y',
  LinuxDo = 'linux_do',
  HackerNews = 'hackernews',
  V2EX = 'v2ex',
  RSS = 'rss'
}

export class Community {
  id: string;
  name: string;
  description: string;
  category: string;
  activeToday: number;
  onlineNow: number;

  constructor(id: string, name: string, description: string = '', category: string = '', activeToday: number = 0, onlineNow: number = 0) {
    this.id = id;
    this.name = name;
    this.description = description;
    this.category = category;
    this.activeToday = activeToday;
    this.onlineNow = onlineNow;
  }
}

export class User {
  id: string;
  username: string;
  avatar: string | Resource;
  role: string | null;

  constructor(id: string, username: string, avatar: string | Resource = '', role: string | null = null) {
    this.id = id;
    this.username = username;
    this.avatar = avatar;
    this.role = role;
  }
}

export class Thread {
  id: string;
  title: string;
  content: string; 
  author: User;
  community: Community;
  timeAgo: string;
  likeCount: number;
  commentCount: number;
  isLiked: boolean;
  tags: string[] | null;

  constructor(id: string, title: string, content: string, author: User, community: Community, timeAgo: string, likeCount: number, commentCount: number, isLiked: boolean, tags: string[] | null = null) {
    this.id = id;
    this.title = title;
    this.content = content;
    this.author = author;
    this.community = community;
    this.timeAgo = timeAgo;
    this.likeCount = likeCount;
    this.commentCount = commentCount;
    this.isLiked = isLiked;
    this.tags = tags;
  }
}

export class Comment {
  id: string;
  author: User;
  content: string;
  timeAgo: string;
  likeCount: number;
  replies: Comment[] | null;

  constructor(id: string, author: User, content: string, timeAgo: string, likeCount: number, replies: Comment[] | null) {
    this.id = id;
    this.author = author;
    this.content = content;
    this.timeAgo = timeAgo;
    this.likeCount = likeCount;
    this.replies = replies;
  }
}

export class ThreadDetailResult {
  thread: Thread;
  comments: Comment[];
  totalPages: number;
  
  constructor(thread: Thread, comments: Comment[], totalPages: number = 1) {
    this.thread = thread;
    this.comments = comments;
    this.totalPages = totalPages;
  }
}

export class ParsedContent {
  pid: string;
  text: string;
  constructor(pid: string, text: string) {
    this.pid = pid;
    this.text = text;
  }
}

export interface ThreadDetailParam {
  thread: Thread;
  service: IForumService;
}

export interface ImageViewerParam {
  url: string;
}

export interface WebVerificationParam {
  siteId: string;
  url: string;
}

export interface BookmarkEntry {
  thread: Thread;
  serviceId: string;
}

export interface AISummaryParam {
  threadId: string;
  content: string;
}
